import Foundation

/// Stable identifiers join independently authored collections. A drug that belongs to two
/// collections has one identity, while racemates and individual stereoisomers may differ.
public struct Drug: Decodable, Identifiable {
    public let id, name, role, summary: String
    public private(set) var aliases, collections: [String]
    public let claims: [Claim]
    public let sharedClaims: [String]?
    public private(set) var listing: CatalogListing? = nil

    /// An ingredient can have several route-specific codes and several study
    /// collections. Keep one trace and one model when merging those memberships.
    mutating func apply(_ listing: CatalogListing) {
        self.listing = listing
        for alias in listing.aliases where !([name] + aliases).contains(where: {
            $0.caseInsensitiveCompare(alias) == .orderedSame
        }) { aliases.append(alias) }
        for group in listing.collections where !collections.contains(group) { collections.append(group) }
    }
}

public struct CatalogListing: Decodable {
    public let subclass: String
    public let aliases, collections, atc: [String]
    public let sources: [String]
}

public struct AtlasNode: Decodable {
    public let name, kind, definition: String
}

public struct Source: Decodable {
    public let title: String
    public let url: URL
}

public enum Strength: String, Decodable {
    case wellSupported = "Well supported"
    case limited = "Limited"
    case uncertain = "Uncertain"
}

public enum Stage: String, Decodable, CaseIterable {
    case target = "Target"
    case signaling = "Signaling"
    case tissue = "Tissue response"
    case clinical = "Clinical observation"
}

public enum Stance: String, Decodable {
    case supports = "Supports"
    case challenges = "Challenges"
    case qualifies = "Qualifies"
}

public enum Directness: String, Decodable {
    case direct = "Direct"
    case indirect = "Indirect"
}

/// Each observation owns a source locator. Sharing a paper never shares its findings
/// between claims, even when a single experiment measured multiple endpoints.
public struct Evidence: Decodable {
    public let source, locator, system, measure, result: String
    public let stance: Stance
    public let directness: Directness
    /// Set only when these substances were compared for this specific measured endpoint.
    public var comparedSubstances: [String]? = nil
}

/// An optional event names the action established by this edge (for example β₁ blockade).
/// Downstream edges can start at that event without treating the receptor as the action.
public struct Claim: Decodable, Identifiable {
    public let id, from, predicate, to, branch, scope, rationale: String
    public let event: String?
    public let stage: Stage
    public let strength: Strength
    public let evidence: [Evidence]
    public func directlyCompares(_ first: String, _ second: String) -> Bool {
        first != second && evidence.contains { observation in
            guard let drugs = observation.comparedSubstances else { return false }
            return drugs.contains(first) && drugs.contains(second)
        }
    }

    public var hasChallenge: Bool { evidence.contains { $0.stance == .challenges } }
}

public struct ContentPack: Decodable {
    public let sources: [String: Source]
    public let nodes: [String: AtlasNode]
    public let drugs: [Drug]
    public let shared: [Claim]?
    public var listings: [String: CatalogListing]? = nil
}

public struct CollectionGuide: Decodable, Identifiable {
    public var id: String { name }
    public let name, symbol, question: String
    public let featured: [String]
    public let required: [String]
}

public struct Edition: Decodable {
    public let version, date: String
    public let packs: [String]
    public let collections: [CollectionGuide]
    public var references: [Source]? = nil
}

/// A reading group aligns two sets of separately scoped claims by branch and stage.
/// It never assigns the result, strength or scope of one drug to the other.
public struct ComparisonGroup: Identifiable {
    public var id: String { branch + "/" + stage.rawValue }
    public let branch: String
    public let stage: Stage
    public let left, right: [Claim]
}


extension ComparisonGroup {
    /// Claims with a common endpoint and setting sit together. Remaining branches stay
    /// visible on their own side, including endpoints with no counterpart in this edition.
    public var endpoints: [EndpointComparison] {
        let ids = Set((left + right).map(\.to)).sorted()
        return ids.map { id in
            EndpointComparison(id: id, left: left.filter { $0.to == id }, right: right.filter { $0.to == id })
        }
    }
}

public struct EndpointComparison: Identifiable {
    public let id: String
    public let left, right: [Claim]
}
