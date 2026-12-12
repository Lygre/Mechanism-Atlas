import Foundation
import XCTest
@testable import AtlasCore

final class ResearchTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testSearchesCoverEveryIdentityAndRemainSeparateFromClinicalFindings() throws {
        let atlas = try Atlas.load(directory: content)
        let review = try ResearchLibrary(directory: content, atlas: atlas)
        let anatomy = try AnatomyLibrary(directory: content, atlas: atlas)
        let molecules = try MoleculeLibrary(directory: content)
        let kinetics = try PharmacokineticsLibrary(directory: content, atlas: atlas)
        try review.validate(atlas: atlas, anatomy: anatomy, molecules: molecules, kinetics: kinetics)
        for drug in atlas.sortedDrugs {
            let entry = try XCTUnwrap(review.entry(for: drug.id))
            XCTAssertEqual(entry.name, drug.name)
            XCTAssertEqual(Set(entry.searches.map(\.kind)).subtracting([.pubchem]),
                           [.mechanism, .human, .pk, .clinical, .fda])
            XCTAssertEqual(entry.cid != nil, entry.searches.contains { $0.kind == .pubchem })
            XCTAssertEqual(entry.targetClaims.isEmpty, drug.targetGap != nil)
            XCTAssertTrue(entry.searches.allSatisfy { $0.candidates.count <= $0.total })
        }
        let probe = try XCTUnwrap(review.entry(for: "damgo"))
        XCTAssertTrue(probe.searches.contains { $0.kind == .human && $0.total > 0 })
        XCTAssertFalse(try XCTUnwrap(anatomy.entry(for: "damgo")).hasHumanFindings)
    }

    func testMissingOrIncorrectResearchCannotBeBundled() throws {
        let atlas = try Atlas.load(directory: content)
        let data = try Data(contentsOf: content.appendingPathComponent("research.json"))
        var records = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: [String: Any]])
        var record = try XCTUnwrap(records.removeValue(forKey: "morphine"))
        XCTAssertThrowsError(try ResearchLibrary(data: JSONSerialization.data(withJSONObject: records), atlas: atlas))
        record["searches"] = []
        records["morphine"] = record
        XCTAssertThrowsError(try ResearchLibrary(data: JSONSerialization.data(withJSONObject: records), atlas: atlas))
    }
}
