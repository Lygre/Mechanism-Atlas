import Foundation
import XCTest
@testable import AtlasCore

final class EditionIntegrityTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testDifferentReadoutsInTheSameStudyRetainSeparateEndpointsAndLocators() throws {
        let atlas = try Atlas.load(directory: content)
        let ocular = atlas.trace("nipradilol")
        let flow = try XCTUnwrap(ocular.first { $0.id == "aut-nipradilol-aqueous-flow" })
        let pressure = try XCTUnwrap(ocular.first { $0.id == "aut-nipradilol-observation-iop" })
        XCTAssertNotEqual(flow.to, pressure.to)
        XCTAssertFalse(flow.evidence.isEmpty)
        XCTAssertFalse(pressure.evidence.isEmpty)
        XCTAssertNotEqual(flow.evidence.first?.measure, pressure.evidence.first?.measure)
        let steps = atlas.pathwaySteps(for: "nipradilol")
        XCTAssertTrue(steps.contains { $0.id.endpoint == pressure.to })
        XCTAssertTrue(steps.contains { $0.id.endpoint == flow.to })
    }

    func testRemovingAReviewedBetaBlockerDecisionFailsPublication() throws {
        let atlas = try Atlas.load(directory: content)
        let audit = try CatalogAudit.load(directory: content, atlas: atlas)
        let incomplete = CatalogAudit(edition: audit.edition, reviewedOn: audit.reviewedOn,
                                      scope: audit.scope, method: audit.method, sources: audit.sources,
                                      candidates: audit.candidates.filter { $0.id != "bupranolol" })
        XCTAssertThrowsError(try ReleaseRoster.verify(atlas: atlas, audit: incomplete)) {
            XCTAssertTrue($0.localizedDescription.contains("bupranolol"))
        }
    }

    func testDroppingAWholeCollectionFailsPublication() throws {
        let session = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.copyItem(at: content, to: session)
        defer { try? FileManager.default.removeItem(at: session) }
        let file = session.appendingPathComponent("edition.json")
        let data = try Data(contentsOf: file)
        var manifest = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        manifest["collections"] = (manifest["collections"] as? [[String: Any]])?.filter { $0["name"] as? String != "Opioids" }
        manifest["packs"] = (manifest["packs"] as? [String])?.filter { $0 != "opioids.json" }
        try JSONSerialization.data(withJSONObject: manifest).write(to: file)
        XCTAssertThrowsError(try {
            let subset = try Atlas.load(directory: session)
            let audit = try CatalogAudit.load(directory: session, atlas: subset)
            try ReleaseRoster.verify(atlas: subset, audit: audit)
        }())
    }
}
