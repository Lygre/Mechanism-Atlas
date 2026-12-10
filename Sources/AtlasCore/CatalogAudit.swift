import Foundation

/// The beta-blocker inventory records the evidence for inclusion independently
/// of the studies that support an ingredient's pharmacological claims.
public struct CatalogAudit: Decodable {
    public enum Disposition: String, Decodable {
        case included = "Included"
        case excluded = "Excluded"
        case unresolved = "Unresolved"
    }

    public struct Candidate: Decodable, Identifiable {
        public let id, name, jurisdiction, note: String
        public let disposition: Disposition
        public let sourceIDs: [String]
    }

    public let edition, reviewedOn, scope, method: String
    public let sources: [String: Source]
    public let candidates: [Candidate]

    public static func load(directory: URL, atlas: Atlas) throws -> CatalogAudit {
        let file = directory.appendingPathComponent("beta-catalog.json")
        do {
            let data = try Data(contentsOf: file)
            return try decode(data, autonomicIDs: Set(atlas.search("", in: "Autonomic Drugs").map(\.id)),
                              atlasDate: atlas.edition.date)
        } catch {
            throw AtlasError("Beta-blocker catalog: \(error.localizedDescription)")
        }
    }

    /// The release checker and edition reader use exactly the same validation.
    /// A research comparator can appear in the app even when excluded from the
    /// clinical beta-blocker inventory; the membership check applies to inclusions.
    static func decode(_ data: Data, autonomicIDs: Set<String>, atlasDate: String) throws -> CatalogAudit {
        let audit = try JSONDecoder().decode(Self.self, from: data)
        guard filled([audit.edition, audit.scope, audit.method]) else {
            throw AtlasError("The catalog needs an edition, scope, and reconciliation method.")
        }
        guard validDate(audit.reviewedOn), validDate(atlasDate), audit.reviewedOn <= atlasDate else {
            throw AtlasError("The review date must be a valid calendar date on or before the atlas edition.")
        }
        for (id, source) in audit.sources {
            guard filled([id, source.title]), let host = source.url.host, !host.isEmpty,
                  ["http", "https"].contains(source.url.scheme?.lowercased()) else {
                throw AtlasError("Invalid catalog source: \(id)")
            }
        }
        var seen = Set<String>()
        for entry in audit.candidates {
            guard filled([entry.id, entry.name, entry.jurisdiction, entry.note]),
                  seen.insert(entry.id).inserted else {
                throw AtlasError("Incomplete or duplicate candidate: \(entry.id)")
            }
            guard !entry.sourceIDs.isEmpty, Set(entry.sourceIDs).count == entry.sourceIDs.count,
                  entry.sourceIDs.allSatisfy({ audit.sources[$0] != nil }) else {
                throw AtlasError("Missing, repeated, or unrecognized catalog source for \(entry.name).")
            }
            switch entry.disposition {
            case .unresolved:
                throw AtlasError("Unresolved catalog decision for \(entry.name).")
            case .included:
                guard autonomicIDs.contains(entry.id) else {
                    throw AtlasError("Included beta blocker \(entry.name) is missing from Autonomic Drugs.")
                }
            case .excluded:
                break
            }
        }
        guard audit.candidates.contains(where: { $0.disposition == .included }) else {
            throw AtlasError("The catalog has no included beta blockers.")
        }
        return audit
    }

    private static func filled(_ fields: [String]) -> Bool {
        fields.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private static func validDate(_ text: String) -> Bool {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let date = formatter.date(from: text) else { return false }
        return formatter.string(from: date) == text
    }
}
