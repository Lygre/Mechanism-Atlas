import XCTest
@testable import AtlasCore

final class CatalogAuditTests: XCTestCase {
    func testBundledCatalogIncludesInternationalHistoricalAndStereochemicalRecords() throws {
        let content = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Content", isDirectory: true)
        let atlas = try Atlas.load(directory: content)
        let audit = try CatalogAudit.load(directory: content, atlas: atlas)
        let included = Set(audit.candidates.filter { $0.disposition == .included }.map(\.id))
        XCTAssertTrue(Set(["nipradilol", "levobetaxolol", "practolol", "atenolol", "s-atenolol"])
            .isSubset(of: included))
        XCTAssertFalse(included.contains("ici-118551"))
        XCTAssertNotNil(atlas.drugs["ici-118551"], "The research comparator remains a selectable substance.")
    }

    private func row(_ id: String = "one", disposition: String = "Included",
                     sourceIDs: [String] = ["register"]) -> [String: Any] {
        ["id": id, "name": id.capitalized, "jurisdiction": "Example jurisdiction",
         "note": "The cited record documents the decision.", "disposition": disposition,
         "sourceIDs": sourceIDs]
    }

    private func audit(rows: [[String: Any]], date: String = "2026-12-10",
                       url: String = "https://example.org/registration") throws -> CatalogAudit {
        let manifest: [String: Any] = [
            "edition": "1", "reviewedOn": date, "scope": "Clinical beta blockers",
            "method": "Reconciled two references", "sources": ["register": ["title": "Registry", "url": url]],
            "candidates": rows
        ]
        return try CatalogAudit.decode(JSONSerialization.data(withJSONObject: manifest),
                                       autonomicIDs: ["one"], atlasDate: "2026-12-10")
    }

    func testClinicalInclusionsAndSourcedExclusions() throws {
        let result = try audit(rows: [row(), row("probe", disposition: "Excluded")])
        XCTAssertEqual(result.candidates.map(\.id), ["one", "probe"])
        XCTAssertEqual(result.sources["register"]?.url.host, "example.org")
    }

    func testReleaseRequiresResolvedDecisionsAndIncludedSubstancesInAutonomicCollection() {
        XCTAssertThrowsError(try audit(rows: [row(), row("two")]))
        XCTAssertThrowsError(try audit(rows: [row(), row("two", disposition: "Unresolved")]))
        XCTAssertThrowsError(try audit(rows: [row(), row("two", disposition: "Draft")]))
        XCTAssertThrowsError(try audit(rows: [row(), row()]))
        XCTAssertThrowsError(try audit(rows: []))
    }

    func testRequiresRealDatesAndResolvableReferencesForEveryDecision() {
        for date in ["2026-02-30", "2026-1-01", "2026-12-11"] {
            XCTAssertThrowsError(try audit(rows: [row()], date: date))
        }
        for sources in [[], ["missing"], ["register", "register"]] {
            XCTAssertThrowsError(try audit(rows: [row(), row("two", disposition: "Excluded", sourceIDs: sources)]))
        }
        XCTAssertThrowsError(try audit(rows: [row()], url: "file:///private/catalog"))
    }
}
