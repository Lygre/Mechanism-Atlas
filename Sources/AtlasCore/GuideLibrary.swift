import Foundation

/// Assay measurements are kept separate from both human outcomes and tissue
/// expression. "Human" here identifies the species of a target protein.
public struct GuideInteraction: Identifiable, Decodable {
    public let id: Int
    public let key, target, targetID, ligandID, species, action: String
    public let references, genes: [String]
    public let metric, result, site, assay, note: String?

    public var url: URL {
        URL(string: "https://www.guidetopharmacology.org/GRAC/LigandDisplayForward?ligandId=" + ligandID)!
    }
}

public struct GuideTarget: Identifiable {
    public let id, name: String
    public let genes: [String]
}

public struct GuideLibrary {
    private struct Database: Decodable {
        let version: String
        let data: [String: [GuideInteraction]]
        let matches: [String]
    }

    private let entries: [String: [GuideInteraction]]
    private let targets: [GuideTarget]
    private let membership: [String: Set<String>]
    public var coveredDrugCount: Int { entries.count }
    public let version: String
    public let matched: Set<String>

    public init(directory: URL, atlas: Atlas) throws {
        let raw = try Data(contentsOf: directory.appendingPathComponent("guide-interactions.json"))
        let source = try JSONDecoder().decode(Database.self, from: raw)
        entries = source.data
        version = source.version
        matched = Set(source.matches)
        guard version == "2026.4", matched.isSubset(of: atlas.drugs.keys), Set(entries.keys).isSubset(of: matched) else {
            throw AtlasError("Guide release or ligand roster mismatch.")
        }
        var index = [String: Set<String>]()
        var names = [String: String]()
        var symbols = [String: Set<String>]()
        var numbers = Set<Int>()
        for (id, rows) in entries {
            for row in rows {
                guard numbers.insert(row.id).inserted, Int(row.ligandID) != nil, Int(row.targetID) != nil,
                      !row.references.isEmpty, row.references.allSatisfy({ Int($0) != nil }),
                      !row.target.isEmpty, !row.species.isEmpty, !row.action.isEmpty,
                      (row.result == nil) == (row.metric == nil) else {
                    throw AtlasError("Invalid Guide entry \(id) at row \(row.id)")
                }
                index[row.targetID, default: []].insert(id)
                names[row.targetID] = row.target
                symbols[row.targetID, default: []].formUnion(row.genes.map { $0.uppercased() })
            }
        }
        membership = index
        targets = names.map { GuideTarget(id: $0.key, name: $0.value, genes: (symbols[$0.key] ?? []).sorted()) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func interactions(for id: String) -> [GuideInteraction] { entries[id] ?? [] }
    public func drugIDs(for target: String) -> Set<String> { membership[target] ?? [] }

    public func targets(matching query: String = "") -> [GuideTarget] {
        let needle = StudyTarget.normalize(query)
        if needle.isEmpty { return query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? targets : [] }
        return targets.filter { target in
            ([target.name] + target.genes).contains { StudyTarget.normalize($0).contains(needle) }
        }
    }
}
