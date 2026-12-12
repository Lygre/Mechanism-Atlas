import Foundation

public struct AtlasError: LocalizedError {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

public struct Atlas {
    public let edition: Edition
    public let drugs: [String: Drug]
    public let nodes: [String: AtlasNode]
    public let sources: [String: Source]
    public let claims: [String: Claim]
    private let adjacency: [String: [Claim]]
    private let traces: [String: [Claim]]
    public let sortedDrugs: [Drug]

    /// Decode exactly the packs named by this edition. Reading never contacts a server.
    public static func load(directory: URL) throws -> Atlas {
        func read<T: Decodable>(_ filename: String, as type: T.Type) throws -> T {
            do {
                let data = try Data(contentsOf: directory.appendingPathComponent(filename))
                return try JSONDecoder().decode(type, from: data)
            } catch {
                throw AtlasError("\(filename): \(error)")
            }
        }
        let edition = try read("edition.json", as: Edition.self)
        guard !edition.packs.isEmpty, Set(edition.packs).count == edition.packs.count else {
            throw AtlasError("The edition needs a unique list of content packs.")
        }
        let packs = try edition.packs.map { try read($0, as: ContentPack.self) }
        return try Atlas(edition: edition, packs: packs)
    }

    public init(edition: Edition, packs: [ContentPack]) throws {
        self.edition = edition
        func failDuplicate<T>(_ old: T, _ new: T) throws -> T {
            throw AtlasError("Duplicate content identifier while joining the edition.")
        }
        var allDrugs = [String: Drug]()
        var allNodes = [String: AtlasNode]()
        var allSources = [String: Source]()
        var allClaims = [String: Claim]()
        var sharedIDs = Set<String>()
        for pack in packs {
            try allNodes.merge(pack.nodes, uniquingKeysWith: failDuplicate)
            try allSources.merge(pack.sources, uniquingKeysWith: failDuplicate)
            for drug in pack.drugs {
                guard allDrugs.updateValue(drug, forKey: drug.id) == nil else {
                    throw AtlasError("Duplicate substance: \(drug.id)")
                }
            }
            let shared = pack.shared ?? []
            sharedIDs.formUnion(shared.map(\.id))
            for claim in pack.drugs.flatMap(\.claims) + shared {
                guard allClaims.updateValue(claim, forKey: claim.id) == nil else {
                    throw AtlasError("Duplicate claim: \(claim.id)")
                }
            }
        }
        let entityIDs = Set(allDrugs.keys).union(allNodes.keys)
        guard entityIDs.count == allDrugs.count + allNodes.count else {
            throw AtlasError("A substance and a biological node share an identifier.")
        }
        let collections = Set(edition.collections.map(\.name))
        var classifications = [String: String]()
        for pack in packs {
            for (id, listing) in pack.listings ?? [:] {
                guard var drug = allDrugs[id], drug.listing == nil, !listing.subclass.isEmpty,
                      !listing.collections.isEmpty, Set(listing.collections).isSubset(of: collections),
                      !listing.sources.isEmpty, listing.sources.allSatisfy({ allSources[$0] != nil }) else {
                    throw AtlasError("Invalid catalog listing for \(id).")
                }
                for code in listing.atc {
                    guard code.range(of: #"^[A-Z][0-9]{2}[A-Z]{2}[0-9]{2}$"#, options: .regularExpression) != nil,
                          classifications.updateValue(id, forKey: code) == nil else {
                        throw AtlasError("Invalid or repeated ingredient code \(code).")
                    }
                }
                drug.apply(listing)
                allDrugs[id] = drug
            }
        }
        guard collections.count == edition.collections.count else { throw AtlasError("Duplicate collection.") }
        for group in edition.collections {
            guard group.featured.count == 2, Set(group.featured).count == 2 else {
                throw AtlasError("\(group.name) needs two different featured substances.")
            }
            for id in group.required + group.featured where allDrugs[id]?.collections.contains(group.name) != true {
                throw AtlasError("\(group.name) is missing the reviewed entry \(id).")
            }
        }
        func filled(_ values: [String]) -> Bool {
            values.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        for (id, node) in allNodes where !filled([id, node.name, node.definition, node.kind]) {
            throw AtlasError("Incomplete biological node: \(id)")
        }
        for (id, source) in allSources {
            guard filled([id, source.title]), source.url.host != nil,
                  ["https", "http"].contains(source.url.scheme?.lowercased()) else {
                throw AtlasError("Invalid source: \(id)")
            }
        }
        var edges = [String: [Claim]]()
        for claim in allClaims.values {
            let entities = [claim.from, claim.to] + [claim.event].compactMap { $0 }
            guard entities.allSatisfy(entityIDs.contains), claim.event.map({ allNodes[$0] != nil }) ?? true else {
                throw AtlasError("Unknown endpoint or event in \(claim.id): \(entities)")
            }
            guard filled([claim.id, claim.predicate, claim.scope, claim.branch, claim.rationale]), !claim.evidence.isEmpty else {
                throw AtlasError("Missing evidence or assessment: \(claim.id)")
            }
            if claim.strength == .wellSupported && !claim.evidence.contains(where: {
                $0.stance == .supports && $0.directness == .direct
            }) {
                throw AtlasError("Well-supported claim needs direct supporting evidence: \(claim.id)")
            }
            for observation in claim.evidence {
                if let compared = observation.comparedSubstances {
                    guard Set(compared).count >= 2, compared.allSatisfy({ allDrugs[$0] != nil }) else {
                        throw AtlasError("Invalid direct comparison on \(claim.id)")
                    }
                }
                guard allSources[observation.source] != nil,
                      filled([observation.locator, observation.system, observation.measure, observation.result]) else {
                    throw AtlasError("Incomplete observation or unknown source on \(claim.id)")
                }
            }
            for id in Set(entities) { edges[id, default: []].append(claim) }
        }
        var routes = [String: [Claim]]()
        for drug in allDrugs.values {
            let refs = drug.sharedClaims ?? []
            guard !drug.collections.isEmpty, Set(drug.collections).isSubset(of: collections),
                  filled([drug.id, drug.name, drug.summary, drug.role]),
                  Set(refs).count == refs.count, refs.allSatisfy(sharedIDs.contains) else {
                throw AtlasError("Invalid substance record or shared claim on \(drug.id)")
            }
            let route = drug.claims + refs.compactMap { allClaims[$0] }
            guard !route.isEmpty, route.contains(where: { $0.from == drug.id || $0.to == drug.id }) else {
                throw AtlasError("No evidence trace for \(drug.id)")
            }
            routes[drug.id] = route
        }
        drugs = allDrugs
        nodes = allNodes
        sources = allSources
        claims = allClaims
        traces = routes
        adjacency = edges.mapValues { $0.sorted { $0.id < $1.id } }
        sortedDrugs = allDrugs.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func label(_ id: String) -> String { drugs[id]?.name ?? nodes[id]?.name ?? id }
    public func trace(_ drugID: String) -> [Claim] { traces[drugID] ?? [] }
    public func related(to nodeID: String) -> [Claim] { adjacency[nodeID] ?? [] }

    public func search(_ query: String, in collection: String? = nil) -> [Drug] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = collection.map { name in sortedDrugs.filter { $0.collections.contains(name) } } ?? sortedDrugs
        if needle.isEmpty { return candidates }
        // Preserve alphabetical order within each tier. A search for morphine
        // should put the ingredient above derivatives and words in class names.
        var exact = [Drug](), prefixes = [Drug](), other = [Drug]()
        for drug in candidates {
            let terms = [drug.name] + drug.aliases + (drug.listing?.atc ?? [])
            if terms.contains(where: { $0.localizedCaseInsensitiveCompare(needle) == .orderedSame }) {
                exact.append(drug)
            } else if terms.contains(where: { $0.range(of: needle, options: [.caseInsensitive, .anchored]) != nil }) {
                prefixes.append(drug)
            } else if terms.contains(where: { $0.localizedStandardContains(needle) })
                        || drug.listing?.subclass.localizedStandardContains(needle) == true {
                other.append(drug)
            }
        }
        return exact + prefixes + other
    }

    /// Align by authored biological branch and stage. Within a group the UI displays
    /// individual claims and their exact endpoints; it does not rank cross-study values.
    public func compare(_ leftID: String, _ rightID: String) -> [ComparisonGroup] {
        pathway(for: leftID, alongside: rightID)
    }

    /// Group only by authored branch, stage and endpoint. Two successive stages may
    /// summarize different experiments; their order alone does not imply causality.
    public func pathway(for drugID: String, alongside otherID: String? = nil) -> [ComparisonGroup] {
        let left = trace(drugID)
        let right = otherID.map(trace) ?? []
        let branches = Set((left + right).map(\.branch)).sorted()
        return Stage.allCases.flatMap { stage in
            branches.compactMap { branch in
                let lhs = left.filter { $0.stage == stage && $0.branch == branch }
                let rhs = right.filter { $0.stage == stage && $0.branch == branch }
                guard !lhs.isEmpty || !rhs.isEmpty else { return nil }
                return ComparisonGroup(branch: branch, stage: stage, left: lhs, right: rhs)
            }
        }
    }
}
