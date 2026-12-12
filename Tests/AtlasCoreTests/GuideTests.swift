import Foundation
import XCTest
@testable import AtlasCore

final class GuideTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testExactIngredientsAndTargetSpecies() throws {
        let atlas = try Atlas.load(directory: content)
        let guide = try GuideLibrary(directory: content, atlas: atlas)
        XCTAssertGreaterThan(guide.coveredDrugCount, 300)
        let measurements = guide.interactions(for: "albuterol")
        XCTAssertTrue(measurements.contains { $0.genes == ["ADRB2"] && $0.species == "Human" && $0.metric == "pEC50" })
        XCTAssertTrue(guide.interactions(for: "damgo").contains { $0.species == "Rat" })
        XCTAssertFalse(guide.interactions(for: "damgo").contains { $0.references.isEmpty })
        XCTAssertTrue(guide.interactions(for: "deschloroketamine").isEmpty)
        // The linked article only identifies a topiramate analogue in the abstract.
        XCTAssertTrue(guide.interactions(for: "methocarbamol").isEmpty)
        XCTAssertTrue(guide.targets(matching: "ADRB2").contains { guide.drugIDs(for: $0.id).contains("albuterol") })
        XCTAssertTrue(guide.targets(matching: "beta 2").contains { $0.genes.contains("ADRB2") })
        XCTAssertTrue(guide.interactions(for: "diazepam").contains { $0.site == "benzodiazepine site" })
        let molecules = try MoleculeLibrary(directory: content)
        for id in atlas.drugs.keys {
            let rows = guide.interactions(for: id)
            if !rows.isEmpty {
                let molecule = try molecules.molecule(for: id)
                XCTAssertTrue(rows.allSatisfy { $0.key == molecule.inchiKey })
                XCTAssertEqual(Set(rows.map(\.id)).count, rows.count)
            }
        }
    }
}
