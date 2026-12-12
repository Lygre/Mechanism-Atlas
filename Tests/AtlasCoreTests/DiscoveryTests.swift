import Foundation
import XCTest
@testable import AtlasCore

final class DiscoveryTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testEveryPathwayRetainsItsOwnClaimsAndScope() throws {
        let atlas = try Atlas.load(directory: content)
        for drug in atlas.sortedDrugs {
            let steps = atlas.pathwaySteps(for: drug.id)
            XCTAssertEqual(Set(steps.map(\.id.stage)), Set(Stage.allCases))
            let trace = atlas.trace(drug.id)
            XCTAssertEqual(steps.flatMap(\.claims).map(\.id).sorted(), trace.map(\.id).sorted(), drug.id)
            for step in steps {
                for claim in step.claims {
                    XCTAssertEqual(claim.to, step.id.endpoint)
                    XCTAssertEqual(claim.branch, step.id.branch)
                    XCTAssertEqual(claim.stage, step.id.stage)
                    let nearby = atlas.related(to: claim.to, for: drug.id)
                    XCTAssertTrue(nearby.contains { $0.id == claim.id })
                    XCTAssertTrue(Set(nearby.map(\.id)).isSubset(of: Set(trace.map(\.id))))
                }
            }
        }
        let morphine = try XCTUnwrap(atlas.claims["op-morphine-pupil"])
        XCTAssertTrue(atlas.continuations(of: morphine, for: "damgo").isEmpty)
    }

    func testTargetIndexSearchAndEvidenceQualifications() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        let target = try XCTUnwrap(library.targets(matching: " ADRB2 ").first)
        XCTAssertEqual(target.id, "aut-beta2")
        XCTAssertTrue(library.targets(matching: "beta-2").contains { $0.id == target.id })
        XCTAssertTrue(library.targets(matching: "μ opioid").contains { $0.id == "op-mor" })
        XCTAssertTrue(library.targets(matching: "NET").contains { $0.id == "st-net" })
        XCTAssertTrue(library.targets(matching: "Dopamine transporter").contains { $0.id == "st-dat" })
        XCTAssertTrue(library.targets(matching: "serotonin transporter").contains { $0.id == "ad-sert" })
        XCTAssertTrue(library.drugIDs(target: target.id).contains("albuterol"))
        XCTAssertFalse(library.drugIDs(target: target.id).contains("proxodolol"))
        XCTAssertTrue(library.drugIDs(target: "st-dat").contains("lisdexamfetamine"))
        let link = try XCTUnwrap(library.entry(for: "lisdexamfetamine")?.targets.first { $0.id == "st-dat" })
        XCTAssertEqual(link.claimID, "st-lisdexamfetamine-conversion")
        XCTAssertEqual(link.via, "dextroamphetamine")
        XCTAssertFalse(library.targets(matching: "ADRB2").contains { $0.id == "aut-beta" })
    }

    func testRegionSearchPreservesLayerAndEvidenceGaps() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        XCTAssertTrue(BodyRegion.matching("cardiovascular").contains(.heart))
        XCTAssertTrue(BodyRegion.matching("airways").contains(.lung))
        XCTAssertTrue(BodyRegion.matching("renal").contains(.kidney))
        XCTAssertEqual(BodyRegion.matching(""), BodyRegion.allCases)
        XCTAssertTrue(library.drugIDs(region: .lung, layer: .humanEffect).contains("albuterol"))
        XCTAssertFalse(library.drugIDs(region: .eye, layer: .humanEffect).contains("damgo"))
        XCTAssertEqual(library.entry(for: "damgo")?.initialLayer, .targetDistribution)
        XCTAssertEqual(library.entry(for: "morphine")?.initialLayer, .humanEffect)
        for drug in atlas.sortedDrugs where drug.targetGap != nil {
            let anatomy = try XCTUnwrap(library.entry(for: drug.id))
            XCTAssertTrue(anatomy.targets.isEmpty)
            XCTAssertFalse(anatomy.sites.contains { $0.layer == .targetDistribution })
            XCTAssertTrue(atlas.trace(drug.id).allSatisfy { $0.stage == .clinical })
            XCTAssertFalse(try XCTUnwrap(drug.listing).sources.isEmpty)
        }
    }
}
