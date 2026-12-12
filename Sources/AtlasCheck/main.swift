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
    try MoleculeLibrary(directory: directory).validate(drugIDs: drugIDs)
    try AnatomyLibrary(directory: directory, atlas: atlas).validate(drugIDs: drugIDs)
    for id in ids {
        let steps = atlas.pathwaySteps(for: id)
        guard Set(steps.map(\.id.stage)) == Set(Stage.allCases),
              steps.flatMap(\.claims).map(\.id).sorted() == atlas.trace(id).map(\.id).sorted() else {
            throw AtlasError("Missing pathway step or incorrect evidence for " + id)
        }
    }
    print("Verified molecular assets, organ surveys and independent pathways for \(ids.count) substances.")
    print("Edition \(atlas.edition.version) · \(atlas.claims.count) claims · \(atlas.sources.count) sources")
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(1)
}
