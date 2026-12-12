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
        let stages = atlas.pathway(for: id)
        guard stages.contains(where: { $0.stage == .target }),
              Set(stages.flatMap(\.left).map(\.id)) == Set(atlas.trace(id).map(\.id)) else {
            throw AtlasError("Missing pathway or incorrect evidence for " + id)
        }
    }
    print("Verified molecular assets, organ surveys and pathway references for \(ids.count) substances.")
    var pairs = 0
    for (index, left) in ids.enumerated() {
        for right in ids.dropFirst(index + 1) {
            let forward = atlas.compare(left, right)
            let reversed = atlas.compare(right, left)
            let steps = atlas.pathwaySteps(for: left, alongside: right)
            let swappedSteps = atlas.pathwaySteps(for: right, alongside: left)
            guard steps.map(\.id) == swappedSteps.map(\.id),
                  steps.flatMap(\.left).map(\.id) == swappedSteps.flatMap(\.right).map(\.id),
                  steps.flatMap(\.right).map(\.id) == swappedSteps.flatMap(\.left).map(\.id),
                  Set(steps.flatMap(\.left).map(\.id)) == Set(atlas.trace(left).map(\.id)),
                  Set(steps.flatMap(\.right).map(\.id)) == Set(atlas.trace(right).map(\.id)),
                  !forward.isEmpty, forward.map(\.id) == reversed.map(\.id),
                  forward.flatMap(\.left).map(\.id) == reversed.flatMap(\.right).map(\.id),
                  forward.flatMap(\.right).map(\.id) == reversed.flatMap(\.left).map(\.id),
                  Set(forward.flatMap(\.left).map(\.id)) == Set(atlas.trace(left).map(\.id)),
                  Set(forward.flatMap(\.right).map(\.id)) == Set(atlas.trace(right).map(\.id)) else {
                throw AtlasError("Pair comparison lost claim identity: \(left), \(right)")
            }
            pairs += 1
        }
    }
    print("Edition \(atlas.edition.version): \(ids.count) substances, \(atlas.claims.count) claims, \(atlas.sources.count) sources; verified \(pairs) pairs and reverse order.")
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(1)
}
