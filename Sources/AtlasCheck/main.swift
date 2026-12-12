#if canImport(AtlasCore)
import AtlasCore
#endif
import Foundation

do {
    let path = CommandLine.arguments.dropFirst().first ?? "Content"
    let directory = URL(fileURLWithPath: path)
    let atlas = try Atlas.load(directory: directory)
    let audit = try CatalogAudit.load(directory: directory, atlas: atlas)
    try ReleaseRoster.verify(atlas: atlas, audit: audit)
    print("Reconciled \(audit.candidates.count) clinical beta-blocker candidates.")
    let ids = atlas.sortedDrugs.map(\.id)
    let drugIDs = Set(ids)
    let molecules = try MoleculeLibrary(directory: directory)
    let guide = try GuideLibrary(directory: directory, atlas: atlas)
    try molecules.validate(drugIDs: drugIDs)
    let anatomy = try AnatomyLibrary(directory: directory, atlas: atlas)
    try anatomy.validate(drugIDs: drugIDs)
    let kinetics = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
    print("Verified pharmacokinetics for \(kinetics.coveredDrugCount) substances.")
    let research = try ResearchLibrary(directory: directory, atlas: atlas)
    try research.validate(atlas: atlas, anatomy: anatomy, molecules: molecules, kinetics: kinetics)
    let entries = ids.compactMap { anatomy.entry(for: $0) }
    let observed = entries.filter { $0.hasHumanFindings && !$0.hasOnlyIndexedTerms }.count
    let indexed = entries.filter(\.hasOnlyIndexedTerms).count
    let series = ids.flatMap { kinetics.profiles(for: $0) }.compactMap(\.series)
    print("Checked \(ids.compactMap { research.entry(for: $0) }.flatMap(\.searches).count) source searches.")
    let linked = entries.filter { $0.targets.contains { !$0.isExample } }.count
    let illustrative = entries.filter { !$0.targets.isEmpty }.count - linked
    print("Target links for \(linked), illustrative pathways only for \(illustrative), Guide interactions for \(guide.coveredDrugCount).")
    print("Human findings beyond indexed terms for \(observed), indexed terms only for \(indexed), no human entries for \(ids.count - observed - indexed).")
    print("Reviewed \(entries.flatMap(\.lessons).count) organ lessons and \(series.count) concentration series.")
    // Use the same resolved fields as the UI, including all exclusions.
    // The optional audit report is written outside the bundled edition.
    var coverage = [["Substance", "ID", "InChIKey", "Collections", "Target evidence", "Guide interactions",
                     "Mapped human observations", "Historical label terms", "Human evidence", "Experimental observations",
                     "Organ lessons", "PK profiles", "PK source coverage", "Routes", "Measured series", "Source queries"]]
    for id in ids {
        let interactions = guide.interactions(for: id)
        if !interactions.isEmpty {
            let model = try molecules.molecule(for: id)
            guard interactions.allSatisfy({ $0.key == model.inchiKey }) else {
                throw AtlasError("Guide identity mismatch for \(id)")
            }
        }
        if CommandLine.arguments.count == 3, let entry = anatomy.entry(for: id),
           let drug = atlas.drugs[id], let review = research.entry(for: id) {
            let human = entry.sites.filter { $0.layer == .humanEffect }
            let terms = human.filter { $0.evidenceKind == .indexedLabel }.count
            let profiles = kinetics.profiles(for: id)
            let routes = Set(profiles.map(\.route)).sorted().joined(separator: " / ")
            let pk = profiles.isEmpty ? "Gap" : profiles.allSatisfy { $0.kind == .index } ? "Index only" : "Label or study"
            let status = human.isEmpty ? "Gap" : entry.hasOnlyIndexedTerms ? "Index only" : "Study, report or label"
            let target = drug.targetGap ?? (entry.targets.allSatisfy(\.isExample) ? "Pathway example only" : "See scoped evidence")
            let row = [drug.name, id, review.key, drug.collections.joined(separator: " / "),
                       target, String(interactions.count),
                       String(human.count - terms), String(terms), status, String(entry.experiments.count),
                       String(entry.lessons.count), String(profiles.count), pk, routes,
                       String(profiles.compactMap(\.series).count), String(review.searches.count)]
            coverage.append(row)
        }
        let steps = atlas.pathwaySteps(for: id)
        guard Set(steps.map(\.id.stage)) == Set(Stage.allCases),
              steps.flatMap(\.claims).map(\.id).sorted() == atlas.trace(id).map(\.id).sorted() else {
            throw AtlasError("Missing pathway step or incorrect evidence for " + id)
        }
    }
    if CommandLine.arguments.count == 3 {
        guard coverage.count == ids.count + 1 else { throw AtlasError("Incomplete coverage report") }
        let csv = coverage.map { row in
            row.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ",")
        }.joined(separator: "\r\n")
        try ("\u{FEFF}" + csv + "\r\n").write(toFile: CommandLine.arguments[2], atomically: true, encoding: .utf8)
    }
    print("Verified molecular assets, organ surveys and independent pathways for \(ids.count) substances.")
    print("Edition \(atlas.edition.version) · \(atlas.claims.count) claims · \(atlas.sources.count) sources")
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(1)
}
