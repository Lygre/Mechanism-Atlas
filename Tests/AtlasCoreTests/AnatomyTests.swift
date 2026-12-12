import XCTest
@testable import AtlasCore

final class AnatomyTests: XCTestCase {
    private var content: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Content")
    }

    func testAllSubstancesHaveIndependentRegionalSurveys() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        for id in atlas.drugs.keys {
            let entry = try XCTUnwrap(library.entry(for: id))
            XCTAssertEqual(entry.survey.map(\.region), BodyRegion.allCases)
            XCTAssertFalse(entry.reviewSources.isEmpty)
            for link in entry.targets {
                XCTAssertTrue(entry.sites.contains { $0.layer == .targetDistribution && $0.claimID == link.claimID },
                              "\(id) lacks measurements when focused on \(link.id)")
            }
            let localClaims = Set(atlas.trace(id).map(\.id))
            for finding in entry.sites {
                XCTAssertTrue(finding.claimID.map(localClaims.contains) ?? true)
                XCTAssertTrue(entry.reviewSources.contains { $0.url == finding.source.url })
            }
        }
        XCTAssertThrowsError(try library.validate(drugIDs: ["morphine"]))
    }

    func testResearchProbeDoesNotInheritHumanEffectsAndRnaIsExplicit() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        let probe = try XCTUnwrap(library.entry(for: "damgo"))
        // A shared human receptor and CHO-cell experiment establish no human
        // miosis for the probe.
        XCTAssertFalse(probe.sites.contains { $0.claimID == "op-morphine-pupil" })
        XCTAssertTrue(probe.sites.contains { $0.evidenceKind == .transcript && $0.detail.contains("messenger RNA") })
        XCTAssertTrue(library.entry(for: "morphine")!.sites.contains {
            $0.region == .eye && $0.layer == .humanEffect && $0.claimID == "op-morphine-pupil"
        })
        XCTAssertFalse(probe.sites.contains { $0.layer == .humanEffect && $0.claimID == "op-damgo-mor" })
    }

    func testActiveMetaboliteContextAndPostmarketingSource() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        let prodrug = try XCTUnwrap(library.entry(for: "lisdexamfetamine"))
        let targets = prodrug.sites.filter { $0.layer == .targetDistribution }
        XCTAssertFalse(targets.isEmpty)
        XCTAssertTrue(targets.allSatisfy { $0.claimID == "st-lisdexamfetamine-conversion" && $0.detail.contains("Dextroamphetamine") })
        for (id, sourceID) in [("lisdexamfetamine", "st-simmler"), ("pinazepam", "ext-e56edd958949ed77")] {
            let drug = try XCTUnwrap(library.entry(for: id))
            let source = try XCTUnwrap(atlas.sources[sourceID])
            let map = drug.sites(in: .targetDistribution)
            XCTAssertTrue(drug.reviewSources.contains { $0.url == source.url })
            XCTAssertTrue(map.allSatisfy { $0.metaboliteAssay?.source.url == source.url &&
                                            $0.metaboliteAssay?.locator.isEmpty == false })
        }
        let signal = try XCTUnwrap(library.entry(for: "bupropion")?.sites.first { $0.region == .blood && $0.evidenceKind == .postmarketingReport })
        XCTAssertTrue(signal.locator.contains("Postmarketing"))
        XCTAssertNil(signal.claimID)
        let scar = try XCTUnwrap(library.entry(for: "practolol")?.sites.first { $0.region == .eye && $0.evidenceKind == .caseReport })
        XCTAssertNotEqual(signal.source.url, scar.source.url)
    }
    func testReviewedSubtypeAndFamilyAttribution() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try AnatomyLibrary(directory: content, atlas: atlas)
        let beta = try XCTUnwrap(library.entry(for: "propranolol"))
        let family = try XCTUnwrap(beta.targets.first { $0.id == "aut-beta" })
        let selected = beta.sites(in: .targetDistribution, focusedOn: family)
        XCTAssertTrue(selected.contains { $0.title.contains("ADRB1") })
        XCTAssertTrue(selected.contains { $0.title.contains("ADRB2") })
        let overview = beta.sites(in: .targetDistribution)
        XCTAssertLessThan(overview.count, beta.sites.filter { $0.layer == .targetDistribution }.count)
        let cocaine = try XCTUnwrap(library.entry(for: "cocaine"))
        let sodium = cocaine.sites.filter { $0.claimID == "st-cocaine-nav15-block" }
        XCTAssertFalse(sodium.isEmpty)
        XCTAssertTrue(sodium.allSatisfy { $0.detail.contains("Naᵥ1.5") })
        XCTAssertFalse(cocaine.sites.contains { $0.title.contains("SCN9A") })
        let historical = try XCTUnwrap(library.entry(for: "proxodolol"))
        let familySites = historical.sites.filter { $0.layer == .targetDistribution }
        XCTAssertTrue(familySites.allSatisfy { $0.title.hasPrefix("Family example") })
        let measured = try XCTUnwrap(atlas.claims["aut-proxodolol-measured-target"]?.evidence.first)
        XCTAssertFalse(measured.result.isEmpty)
        XCTAssertEqual(atlas.sources[measured.source]?.url.lastPathComponent, "7914115")
    }

}
