import Foundation

/// Queries are stored to make omissions and uncertainty auditable. Candidates
/// can never be converted to clinical or mechanism observations by this loader.
public enum ResearchTopic: String, CaseIterable, Decodable {
    case mechanism, human, pk, clinical, fda, pubchem

    public var title: String {
        switch self {
        case .mechanism: "Molecular mechanism"
        case .human: "Effects in people"
        case .pk: "Pharmacokinetics"
        case .clinical: "Human studies indexed in PubMed"
        case .fda: "US labels sampled"
        case .pubchem: "PubChem annotations screened"
        }
    }

    fileprivate var hosts: [String] {
        switch self {
        case .pubchem: ["pubchem.ncbi.nlm.nih.gov"]
        case .clinical: ["eutils.ncbi.nlm.nih.gov"]
        case .fda: ["api.fda.gov"]
        default: ["eutils.ncbi.nlm.nih.gov", "www.ebi.ac.uk"]
        }
    }
}

public struct ResearchQuery: Decodable, Identifiable {
    public struct Candidate: Decodable {
        public enum Match: String, Decodable {
            case title, abstract, ingredient, mixture, unresolved, retracted
        }
        public let id: String
        public let match: Match
    }
    public var id: ResearchTopic { kind }
    public let kind: ResearchTopic
    public let total: Int
    public let date: String
    public let candidates: [Candidate]
    public let url: URL

    public var provider: String {
        switch url.host {
        case "www.ebi.ac.uk": "Europe PMC"
        case "api.fda.gov": "openFDA"
        case "pubchem.ncbi.nlm.nih.gov": "PubChem"
        default: "PubMed"
        }
    }

    public var nameHits: Int {
        candidates.filter { [.title, .abstract, .ingredient].contains($0.match) }.count
    }

    fileprivate func valid(date expected: String, cid: Int?) -> Bool {
        guard date == expected, kind.hosts.contains(url.host ?? ""), url.scheme == "https",
              total >= candidates.count, url.user == nil, url.password == nil else { return false }
        switch kind {
        case .pubchem:
            guard let cid else { return false }
            return candidates.isEmpty && url.path == "/rest/pug_view/data/compound/\(cid)/JSON"
        case .fda:
            return candidates.count == total && candidates.allSatisfy {
                UUID(uuidString: $0.id) != nil && [.ingredient, .mixture, .unresolved].contains($0.match)
            }
        default:
            return (total == 0 || !candidates.isEmpty) && candidates.allSatisfy {
                (Int($0.id) ?? 0) > 0 && ![.ingredient, .mixture].contains($0.match)
            }
        }
    }
}

public struct ResearchRecord: Decodable {
    public let name, key: String
    public let cid: Int?
    public let targetClaims, humanSources, profiles: [String]
    public let searches: [ResearchQuery]
}

public struct ResearchLibrary {
    private let records: [String: ResearchRecord]
    public func entry(for id: String) -> ResearchRecord? { records[id] }

    public init(directory: URL, atlas: Atlas) throws {
        let data = try Data(contentsOf: directory.appendingPathComponent("research.json"))
        try self.init(data: data, atlas: atlas)
    }

    init(data: Data, atlas: Atlas) throws {
        records = try JSONDecoder().decode([String: ResearchRecord].self, from: data)
        guard Set(records.keys) == Set(atlas.drugs.keys) else {
            throw AtlasError("The search ledger must cover exactly this edition.")
        }
        for (id, record) in records {
            let expected = ResearchTopic.allCases.filter { $0 != .pubchem || record.cid != nil }
            guard record.name == atlas.drugs[id]?.name,
                  record.searches.count == expected.count, Set(record.searches.map(\.kind)) == Set(expected),
                  record.searches.allSatisfy({ $0.valid(date: atlas.edition.date, cid: record.cid) }) else {
                throw AtlasError("Incomplete or stale research ledger for \(id).")
            }
        }
    }

    /// Only the release checker opens every model. During a study, an individual
    /// model remains on disk until the student opens the molecule.
    public func validate(atlas: Atlas, anatomy: AnatomyLibrary, molecules: MoleculeLibrary,
                         kinetics: PharmacokineticsLibrary) throws {
        for (id, record) in records {
            let molecule = try molecules.molecule(for: id)
            guard record.key == molecule.inchiKey, let entry = anatomy.entry(for: id) else {
                throw AtlasError("Chemical identity mismatch for \(id).")
            }
            let clinical = entry.sites.filter { $0.id.hasPrefix(id + "/human/") }
            let targets = Set(record.targetClaims)
            let trace = Set(atlas.trace(id).map(\.id))
            guard targets.isSubset(of: trace), Set(entry.targets.map(\.claimID)).isSubset(of: targets),
                  targets.isEmpty == (atlas.drugs[id]?.targetGap != nil),
                  Set(clinical.map { $0.source.url.absoluteString }) == Set(record.humanSources),
                  kinetics.profiles(for: id).map(\.id).sorted() == record.profiles else {
                throw AtlasError("Research ledger disagrees with released evidence for \(id).")
            }
        }
    }
}
