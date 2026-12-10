import AtlasCore
import Foundation

do {
    let path = CommandLine.arguments.dropFirst().first ?? "Content"
    let atlas = try Atlas.load(directory: URL(fileURLWithPath: path))
    let ids = atlas.sortedDrugs.map(\.id)
    var pairs = 0
    for (index, left) in ids.enumerated() {
        for right in ids.dropFirst(index + 1) {
            let forward = atlas.compare(left, right)
            let reversed = atlas.compare(right, left)
            guard !forward.isEmpty, forward.map(\.id) == reversed.map(\.id),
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
