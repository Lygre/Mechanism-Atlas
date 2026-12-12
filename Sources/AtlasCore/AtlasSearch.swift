import Foundation

public enum AtlasSearchKind: String, CaseIterable, Identifiable {
    case drug, target, guide, region, group, claim, finding, assay, source

    public var id: Self { self }
    public var title: String {
        switch self {
        case .drug: "Drugs"
        case .target: "Pathway targets"
        case .guide: "Guide targets"
        case .region: "Body systems and organs"
        case .group: "Annotated molecular groups"
        case .claim: "Claims"
        case .finding: "Findings"
        case .assay: "Guide assay records"
        case .source: "Sources"
        }
    }

    public var opensDirectory: Bool {
        switch self {
        case .target, .guide, .region, .group, .source: true
        default: false
        }
    }
}

/// One precise destination in a grouped result. Two annotations on the same
/// molecule, or two cited measurements from one paper, remain selectable.
public struct AtlasSearchMatch: Hashable, Identifiable {
    public let id: String
    public let drugID: String
    public let detail: String
    public let destination: StudyDestination
    fileprivate let claimID: String?

    init(_ drugID: String, _ location: StudyLocation, _ detail: String, key: String = "", claimID: String? = nil) {
        self.id = key.isEmpty ? drugID : drugID + "/" + key
        self.drugID = drugID
        self.detail = detail
        self.destination = StudyDestination(drugID: drugID, location: location)
        self.claimID = claimID
    }
}

public struct AtlasSearchHit: Hashable, Identifiable {
    public let id: String
    public let kind: AtlasSearchKind
    public let title, explanation: String
    public let matches: [AtlasSearchMatch]
    public var drugIDs: Set<String> { Set(matches.map(\.drugID)) }

    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Immutable and edition-scoped. Build once off the main thread. A search
/// never decodes a file, validates geometry or touches the user's library.
public struct AtlasSearchIndex {
    private let coverage: CoverageIndex
    private let documents: [SearchDocument]
    private let challenged: Set<String>

    public init(atlas: Atlas, anatomy: AnatomyLibrary, guide: GuideLibrary,
                kinetics: PharmacokineticsLibrary, molecules: MoleculeLibrary, research: ResearchLibrary) {
        coverage = CoverageIndex(atlas: atlas, anatomy: anatomy, guide: guide, kinetics: kinetics)
        challenged = Set(atlas.claims.values.filter(\.hasChallenge).map(\.id))
        var builder = SearchBuilder(atlas: atlas)
        builder.directories(anatomy: anatomy, guide: guide)
        for drug in atlas.sortedDrugs {
            guard let entry = anatomy.entry(for: drug.id) else { continue }
            builder.study(drug, entry: entry, guide: guide, kinetics: kinetics)
            if let key = research.entry(for: drug.id)?.key,
               let annotations = molecules.searchFeatures(for: drug.id, identity: key) {
                builder.annotations(annotations)
            }
        }
        documents = builder.finish(molecules: molecules)
    }

    public func drugIDs(filter: CoverageFilter = .init(), favorites: Set<String> = [],
                        scope: Set<String>? = nil) -> Set<String> {
        coverage.drugIDs(filter: filter, favorites: favorites, scope: scope)
    }

    public func matches(in hit: AtlasSearchHit, filter: CoverageFilter, favorites: Set<String>) -> [AtlasSearchMatch] {
        matches(in: hit.matches, filter: filter, eligible: drugIDs(filter: filter, favorites: favorites))
    }

    private func matches(in candidates: [AtlasSearchMatch], filter: CoverageFilter, eligible: Set<String>) -> [AtlasSearchMatch] {
        let requireChallenge = filter.requirements.contains(.challenged)
        return candidates.filter { match in
            guard eligible.contains(match.drugID) else { return false }
            if requireChallenge, let claim = match.claimID, !challenged.contains(claim) { return false }
            switch match.destination.location {
            case .organ(let region, let layer), .site(let region, let layer, _):
                return (filter.regions.isEmpty || filter.regions.contains(region)) &&
                       (filter.layers.isEmpty || filter.layers.contains(layer))
            default: return true
            }
        }
    }

    public func search(_ query: String, filter: CoverageFilter = .init(), favorites: Set<String> = [],
                       scope: Set<String>? = nil) -> [AtlasSearchHit] {
        let needle = StudyTarget.normalize(query)
        guard !needle.isEmpty else { return [] }
        let eligible = drugIDs(filter: filter, favorites: favorites, scope: scope)
        guard !eligible.isEmpty else { return [] }
        let bytes = Data(needle.utf8)
        var exact = [AtlasSearchHit](), prefix = [AtlasSearchHit](), other = [AtlasSearchHit]()
        for document in documents {
            if Task.isCancelled { return [] }
            guard document.searchable.range(of: bytes) != nil else { continue }
            let matches = matches(in: document.matches, filter: filter, eligible: eligible)
            guard !matches.isEmpty else { continue }
            guard let result = document.match(needle, matches: matches) else { continue }
            switch result.rank {
            case .exact: exact.append(result.hit)
            case .prefix: prefix.append(result.hit)
            case .other: other.append(result.hit)
            }
        }
        return exact + prefix + other
    }
}

/// Keep the original field for match explanations. A zero byte between
/// normalized fields prevents a query from spanning unrelated measurements.
private struct SearchDocument {
    let id: String
    let kind: AtlasSearchKind
    let title: String
    let matches: [AtlasSearchMatch]
    let searchable: Data
    let fields: [(label: String, value: String, normalized: String)]

    init(_ kind: AtlasSearchKind, _ key: String, _ title: String, _ terms: [(String, String)],
         _ matches: [AtlasSearchMatch]) {
        self.id = kind.rawValue + "-" + key
        self.kind = kind
        self.title = title
        self.matches = matches
        fields = terms.filter { !$0.1.isEmpty }.map { ($0.0, $0.1, StudyTarget.normalize($0.1)) }
        searchable = Data(fields.map(\.normalized).joined(separator: "\0").utf8)
    }

    enum Rank: Int { case exact, prefix, other }

    func match(_ needle: String, matches: [AtlasSearchMatch]) -> (rank: Rank, hit: AtlasSearchHit)? {
        let exact = fields.first { $0.normalized == needle }
        let prefix = exact ?? fields.first { $0.normalized.hasPrefix(needle) }
        guard let selected = prefix ?? fields.first(where: { $0.normalized.contains(needle) }) else { return nil }
        let rank: Rank = exact != nil ? .exact : (prefix != nil ? .prefix : .other)
        // Several catalog records can use different titles for one URL.
        let heading = kind == .source ? selected.value : title
        let explanation: String
        if kind == .source {
            explanation = matches.count == 1 ? "Source title · " + matches[0].detail : "Source title · \(matches.count) study locations"
        } else if heading == selected.value, let match = matches.first, !kind.opensDirectory {
            explanation = selected.label + " · " + Self.excerpt(match.detail, key: "", needle: needle)
        } else {
            explanation = selected.label + " · " + Self.excerpt(selected.value, key: selected.normalized, needle: needle)
        }
        return (rank, AtlasSearchHit(id: id, kind: kind, title: heading, explanation: explanation, matches: matches))
    }

    private static func excerpt(_ text: String, key: String, needle: String) -> String {
        guard text.utf8.count > 144 else { return text }
        // Find a phrase even when the typed spelling spans several words
        // or uses Greek letters and subscripts.
        var prior = key.range(of: needle).map { key[..<$0.lowerBound].utf8.count } ?? 0
        var start = text.startIndex
        if prior > 60 {
            for word in text.split(whereSeparator: \.isWhitespace) {
                prior -= StudyTarget.normalize(String(word)).utf8.count
                if prior < 0 {
                    start = text.index(word.startIndex, offsetBy: -32, limitedBy: text.startIndex) ?? text.startIndex
                    break
                }
            }
        }
        let snippet = text[start...].prefix(144)
        return (start > text.startIndex ? "…" : "") + snippet + (snippet.endIndex < text.endIndex ? "…" : "")
    }
}

private struct SearchBuilder {
    let atlas: Atlas
    private var documents = [SearchDocument]()
    private var groups = [String: [AtlasSearchMatch]]()
    private var sources = [URL: SourceEntries]()

    init(atlas: Atlas) { self.atlas = atlas }

    private struct SourceEntries {
        var titles = Set<String>()
        var matches = [AtlasSearchMatch]()
        var seen = Set<String>()
    }

    private mutating func cite(_ source: Source, _ match: AtlasSearchMatch) {
        sources[source.url, default: SourceEntries()].titles.insert(source.title)
        if sources[source.url, default: SourceEntries()].seen.insert(match.id).inserted {
            sources[source.url, default: SourceEntries()].matches.append(match)
        }
    }

    mutating func directories(anatomy: AnatomyLibrary, guide: GuideLibrary) {
        for region in BodyRegion.allCases {
            let terms = [("Region", region.title), ("System", region.system.rawValue), ("Related terms", region.keywords)] +
                region.keywords.split(separator: " ").map { ("Related term", String($0)) }
            for layer in AnatomyLayer.allCases {
                let ids = anatomy.drugIDs(region: region, layer: layer)
                let matches = atlas.sortedDrugs.filter { ids.contains($0.id) }.map {
                    AtlasSearchMatch($0.id, .organ(region, layer), layer.title)
                }
                documents.append(SearchDocument(.region, region.rawValue + "-" + layer.rawValue,
                    region.title + " · " + layer.title, terms, matches))
            }
        }
        for target in anatomy.targets() {
            var terms = [("Pathway", target.name), ("Target ID", target.id)]
            terms += target.synonyms.map { ("Synonym", $0) }
            terms += target.searchGenes.map { ("Gene", $0) }
            let ids = anatomy.drugIDs(target: target.id)
            let matches = atlas.sortedDrugs.compactMap { drug -> AtlasSearchMatch? in
                guard ids.contains(drug.id), let link = anatomy.entry(for: drug.id)?.targets.first(where: {
                    $0.id == target.id && !$0.isExample
                }) else { return nil }
                let via = link.via.map { "Via " + atlas.label($0) + " · " } ?? ""
                return AtlasSearchMatch(drug.id, .target(target.id), via + link.action + " " + target.name,
                                        claimID: link.claimID)
            }
            documents.append(SearchDocument(.target, target.id, target.name, terms, matches))
        }
        for target in guide.targets() {
            let terms = [("Guide target", target.name), ("Guide ID", target.id)] + target.genes.map { ("Gene", $0) }
            let ids = guide.drugIDs(for: target.id)
            let matches = atlas.sortedDrugs.filter { ids.contains($0.id) }.map {
                AtlasSearchMatch($0.id, .guide(target: target.id), "Guide interactions · " + target.name)
            }
            documents.append(SearchDocument(.guide, target.id, target.name, terms, matches))
        }
    }

    mutating func study(_ drug: Drug, entry: DrugAnatomy, guide: GuideLibrary, kinetics: PharmacokineticsLibrary) {
        var terms = [("Name", drug.name), ("Drug ID", drug.id)]
        terms += drug.aliases.map { ("Alias", $0) }
        terms += (drug.listing?.atc ?? []).map { ("ATC", $0) }
        if let subclass = drug.listing?.subclass { terms.append(("Subclass", subclass)) }
        else { terms.append(("Role", drug.role)) }
        documents.append(SearchDocument(.drug, drug.id, drug.name, terms, [AtlasSearchMatch(drug.id, .drug, drug.role)]))

        var cited = Set<URL>()
        for claim in atlas.trace(drug.id) {
            let title = atlas.label(claim.from) + " " + claim.predicate + " " + atlas.label(claim.to)
            var fields = [("Claim", title), ("Claim ID", claim.id), ("Branch", claim.branch), ("Stage", claim.stage.rawValue),
                          ("Scope", claim.scope), ("Assessment", claim.rationale)]
            for evidence in claim.evidence {
                fields += [("Measured", evidence.measure), ("Setting", evidence.system), ("Result", evidence.result)]
                if let source = atlas.sources[evidence.source] {
                    let anchor = evidence.readerAnchor
                    cite(source, AtlasSearchMatch(drug.id, .citation(claim: claim.id, source: anchor),
                        title + " · " + evidence.locator, key: claim.id + "/" + anchor, claimID: claim.id))
                    cited.insert(source.url)
                }
            }
            let match = AtlasSearchMatch(drug.id, .claim(claim.id), claim.scope, claimID: claim.id)
            let heading = claim.from == drug.id ? title : drug.name + " · " + title
            documents.append(SearchDocument(.claim, drug.id + "-" + claim.id, heading, fields, [match]))
        }

        // Index the same deduplicated measurements the unfocused map displays.
        // For a tissue study, the additional paragraphs concern the associated
        // drug claim. Index that evidence once above in its own reader.
        var seen = Set<String>()
        for layer in AnatomyLayer.allCases {
            for site in entry.sites(in: layer) {
                let anchor = site.readerAnchor
                guard seen.insert(anchor).inserted else { continue }
                let title = site.region.title + " · " + site.title
                let observation = layer == .humanEffect ? site.detail : String(site.detail.prefix { $0 != "\n" })
                let fields = [(site.evidenceKind.title, site.title), (site.evidenceKind.title, observation)]
                let match = AtlasSearchMatch(drug.id, .site(site.region, layer, id: anchor),
                    title + " · " + site.locator, key: anchor, claimID: site.claimID)
                documents.append(SearchDocument(.finding, drug.id + "-" + anchor,
                    drug.name + " · " + title, fields, [match]))
                cite(site.source, match)
                cited.insert(site.source.url)
            }
        }
        for region in BodyRegion.allCases {
            guard let lesson = entry.lessons[region] else { continue }
            let heading = region.title + " · Organ lesson"
            let fields = [("Action", lesson.action), ("Signaling", lesson.signaling),
                          ("Tissue response", lesson.tissue), ("Interpretation", lesson.interpretation)]
            let match = AtlasSearchMatch(drug.id, .organ(region, .humanEffect),
                heading + " · " + lesson.citation.locator, key: "lesson/" + region.rawValue)
            documents.append(SearchDocument(.finding, drug.id + "-lesson-" + region.rawValue,
                drug.name + " · " + heading, fields, [match]))
            cite(lesson.citation.source, match)
            cited.insert(lesson.citation.source.url)
        }
        let listings = (drug.listing?.sources ?? []).compactMap { atlas.sources[$0] }
        for source in entry.reviewSources + listings {
            if cited.contains(source.url) {
                sources[source.url, default: SourceEntries()].titles.insert(source.title)
            } else {
                cite(source, AtlasSearchMatch(drug.id, .source(source.url), "Study sources"))
            }
        }
        for row in guide.interactions(for: drug.id) {
            var fields = [("Guide row", String(row.id)), ("Assay target", row.target), ("Species", row.species),
                          ("Action", row.action), ("Site", row.site ?? ""), ("Assay", row.assay ?? ""),
                          ("Note", row.note ?? ""), ("Metric", row.metric ?? ""), ("Result", row.result ?? "")]
            fields += row.genes.map { ("Assay gene", $0) }
            fields += row.references.map { ("PubMed", $0) }
            let detail = [row.species, row.action, row.metric, row.result].compactMap { $0 }.joined(separator: " · ")
            let match = AtlasSearchMatch(drug.id, .guide(target: row.targetID, row: row.id), detail)
            documents.append(SearchDocument(.assay, String(row.id),
                drug.name + " · " + row.target + " · " + detail + " · Row \(row.id)", fields, [match]))
        }
        for profile in kinetics.profiles(for: drug.id) {
            let detail = profile.route + " · " + profile.formulation
            let match = AtlasSearchMatch(drug.id, .kinetics(profile: profile.id), detail, key: profile.id)
            cite(profile.source, match)
            var fields = [("PK profile", profile.id), ("Formulation", profile.formulation), ("Context", profile.context),
                          ("Route", profile.route), ("Population", profile.population)]
            for finding in profile.findings {
                fields.append(("PK finding", finding.phase.title))
                fields.append((finding.phase.title, (finding.time.map { $0 + " · " } ?? "") + finding.detail))
            }
            documents.append(SearchDocument(.finding, profile.id, drug.name + " · " + detail, fields, [match]))
            if let series = profile.series {
                for sample in series.samples {
                    let time = sample.minutes.formatted() + " min"
                    let value = sample.value.formatted() + " " + series.unit
                    let point = AtlasSearchMatch(drug.id, .kinetics(profile: profile.id, minutes: sample.minutes), detail)
                    documents.append(SearchDocument(.finding, profile.id + "/" + String(sample.minutes),
                        drug.name + " · " + detail + " · " + time, [("Sample", time), (series.matrix, value)], [point]))
                }
            }
        }
    }

    mutating func annotations(_ index: MoleculeLibrary.FeatureIndex) {
        for (offset, group) in index.groups.enumerated() {
            let key = group.occurrenceID
            let location = StudyLocation.group(key: group.key, occurrence: key, fingerprint: index.modelSHA256)
            let detail = "Atoms " + group.atoms.map { String($0 + 1) }.joined(separator: ", ")
            let match = AtlasSearchMatch(index.drugID, location, detail, key: key)
            groups[group.key, default: []].append(match)
            for note in index.notes where note.group == offset {
                cite(Source(title: note.title, url: note.url), match)
            }
        }
    }

    mutating func finish(molecules: MoleculeLibrary) -> [SearchDocument] {
        for (key, matches) in groups {
            guard let definition = molecules.definition(for: key) else { continue }
            let terms = [(definition.kind.title, definition.title), ("Annotation", key)]
            documents.append(SearchDocument(.group, key, definition.title, terms, matches))
        }
        for (url, entries) in sources {
            let titles = entries.titles.sorted()
            guard let name = titles.first else { continue }
            documents.append(SearchDocument(.source, url.absoluteString, name,
                titles.map { ("Source", $0) }, entries.matches))
        }
        // Exact, prefix and broad results retain this order, independent of
        // dictionary enumeration and the order in which packs were decoded.
        let order = Dictionary(uniqueKeysWithValues: AtlasSearchKind.allCases.enumerated().map { ($1, $0) })
        documents.sort {
            (order[$0.kind, default: 0], $0.title, $0.id) < (order[$1.kind, default: 0], $1.title, $1.id)
        }
        return documents
    }
}
