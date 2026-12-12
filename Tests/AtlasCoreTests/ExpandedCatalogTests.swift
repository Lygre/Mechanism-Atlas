import Foundation
import XCTest
@testable import AtlasCore

final class ExpandedCatalogTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testEditionCoverageAndIndependentIdentityChecks() throws {
        let atlas = try Atlas.load(directory: content)
        let audit = try CatalogAudit.load(directory: content, atlas: atlas)
        try ReleaseRoster.verify(atlas: atlas, audit: audit)
        XCTAssertEqual(atlas.drugs.count, 990)
        XCTAssertEqual(atlas.drugs.values.flatMap { $0.listing?.atc ?? [] }.count, 637)
        let molecules = try MoleculeLibrary(directory: content)
        var keys = Set<String>()
        for drug in atlas.sortedDrugs {
            let model = try molecules.molecule(for: drug.id)
            XCTAssertTrue(keys.insert(model.inchiKey).inserted, drug.id)
            if drug.targetGap == nil, drug.claims.first?.id.hasPrefix("ext-") == true {
                let stages = Set(atlas.trace(drug.id).map(\.stage))
                // The new assay-only observations and metabolite link have
                // no downstream response in this compound's evidence trace.
                let limited = ["carbromal", "dimetacrine", "etamivan", "pinazepam", "pyrithyldione"]
                if limited.contains(drug.id) {
                    XCTAssertTrue(stages.contains(.target))
                    XCTAssertTrue(stages.isDisjoint(with: [.signaling, .tissue]))
                    let target = try XCTUnwrap(drug.claims.first { $0.stage == .target })
                    XCTAssertTrue(target.to == "nordazepam" || target.evidence.allSatisfy { $0.experiment == .assay })
                } else {
                    XCTAssertTrue(stages.isSuperset(of: [.target, .signaling, .tissue]), drug.id)
                }
                XCTAssertNotNil(drug.listing, drug.id)
            }
        }
        let xenon = try molecules.molecule(for: "xenon")
        XCTAssertEqual(xenon.atoms.map(\.element), ["Xe"])
        XCTAssertTrue(xenon.bonds.isEmpty)
    }

    func testSearchDisambiguatesSynonymsCodesAndCrossListings() throws {
        let atlas = try Atlas.load(directory: content)
        XCTAssertEqual(atlas.search(" morphine ").first?.id, "morphine")
        XCTAssertEqual(atlas.search("n06ab04").map(\.id), ["citalopram"])
        XCTAssertTrue(atlas.search("SSRI", in: "Antidepressants").contains { $0.id == "citalopram" })
        XCTAssertEqual(atlas.search("pethidine").first?.id, "meperidine")
        XCTAssertTrue(atlas.search("N02AB02", in: "Sedatives").isEmpty)
        XCTAssertEqual(atlas.search("2-FDCK").first?.id, "2-fluorodeschloroketamine")
        for group in ["Opioids", "Antidepressants"] {
            XCTAssertEqual(atlas.search("Stablon", in: group).first?.id, "tianeptine")
        }
    }

    func testUnresolvedTargetsRetainIndependentLabelReports() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        let indexed = try XCTUnwrap(library.entry(for: "acetylcholine"))
        XCTAssertTrue(indexed.sites.contains { $0.evidenceKind == .indexedLabel && $0.region == .heart })
        for drug in atlas.sortedDrugs where drug.targetGap != nil {
            let entry = try XCTUnwrap(library.entry(for: drug.id))
            XCTAssertTrue(entry.targets.isEmpty)
            XCTAssertTrue(entry.sites.allSatisfy { $0.layer == .humanEffect })
            XCTAssertFalse(drug.summary.isEmpty)
        }
        let paraldehyde = try XCTUnwrap(library.entry(for: "paraldehyde"))
        XCTAssertTrue(paraldehyde.hasHumanFindings)
    }
}
