import Foundation
import XCTest
@testable import AtlasCore

final class OrganStudyTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testIsolatedHumanTissueIsExperimental() throws {
        let atlas = try Atlas.load(directory: content)
        let anatomy = try AnatomyLibrary(directory: content, atlas: atlas)
        for id in ["metoprolol", "propranolol", "carvedilol", "nebivolol", "celiprolol", "ici-118551"] {
            let entry = try XCTUnwrap(anatomy.entry(for: id))
            XCTAssertTrue(entry.experiments.contains { $0.model == .isolatedTissue }, id)
            XCTAssertFalse(entry.sites.contains { $0.claimID == "aut-myocardial-cyclase-inhibition" })
            for site in entry.sites where site.layer == .humanEffect {
                XCTAssertFalse(site.detail.localizedCaseInsensitiveContains("isolated human"), site.id)
            }
        }
        let prodrug = try XCTUnwrap(anatomy.entry(for: "lisdexamfetamine"))
        XCTAssertFalse(prodrug.sites.contains { $0.layer == .humanEffect && $0.claimID == "st-lisdexamfetamine-conversion" })
        XCTAssertTrue(prodrug.experiments.contains { $0.claimID == "st-lisdexamfetamine-conversion" })
    }

    func testDifferentModelsAndConflictingResultsStayAttachedToTheirObservations() throws {
        let atlas = try Atlas.load(directory: content)
        let anatomy = try AnatomyLibrary(directory: content, atlas: atlas)
        let entry = try XCTUnwrap(anatomy.entry(for: "bupropion"))
        let human = entry.sites.filter { $0.layer == .humanEffect && $0.claimID == "ad-bupropion-dat-pet" }
        XCTAssertEqual(human.count, 2)
        XCTAssertEqual(Set(human.map(\.source.url)).count, 2)
        let dopamine = try XCTUnwrap(entry.sites.first { $0.claimID == "ad-bupropion-dopamine" })
        XCTAssertEqual(dopamine.outcome, .uncertain)
        XCTAssertTrue(dopamine.detail.contains("no significant"))
        let animal = try XCTUnwrap(entry.experiments.first { $0.claimID == "ad-bupropion-dopamine" })
        XCTAssertEqual(animal.model, .animal)
        XCTAssertTrue(animal.evidence.system.contains("Rats"))
        XCTAssertEqual(dopamine.source.url, animal.source.url)
        XCTAssertNotEqual(dopamine.locator, animal.evidence.locator)
    }

    func testEvidenceLayersAndNormalPhysiologyCoverTheWholeRoster() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        XCTAssertEqual(Set(BodySystem.allCases.flatMap(\.regions)), Set(BodyRegion.allCases))
        for region in BodyRegion.allCases {
            let lesson = try XCTUnwrap(library.physiology(for: region))
            XCTAssertFalse(lesson.normal.isEmpty)
            XCTAssertFalse(lesson.interpretation.isEmpty)
            XCTAssertFalse(lesson.citation.locator.isEmpty)
            XCTAssertEqual(lesson.citation.source.url.scheme, "https")
        }
        for id in atlas.drugs.keys {
            let entry = try XCTUnwrap(library.entry(for: id))
            for site in entry.sites {
                XCTAssertEqual(site.layer == .humanEffect, site.outcome != nil)
            }
            for experiment in entry.experiments {
                XCTAssertTrue(atlas.trace(id).contains { $0.id == experiment.claimID })
            }
            if !entry.hasHumanFindings && !entry.targets.isEmpty {
                XCTAssertEqual(entry.initialLayer, .targetDistribution)
            }
        }
        let probe = try XCTUnwrap(library.entry(for: "damgo"))
        XCTAssertFalse(probe.hasHumanFindings)
        XCTAssertTrue(probe.experiments.contains { $0.model == .assay && $0.claimID == "op-damgo-mor" })
        let heart = try XCTUnwrap(library.entry(for: "propranolol")?.lessons[.heart])
        XCTAssertEqual(heart.citation.source.url.host, "dailymed.nlm.nih.gov")
        XCTAssertFalse(heart.signaling.isEmpty)
        let lung = try XCTUnwrap(library.entry(for: "albuterol"))
        XCTAssertTrue(lung.sites.contains { $0.region == .lung && $0.outcome == .therapeutic })
        XCTAssertTrue(lung.sites.contains { $0.outcome == .adverse })
    }
}
