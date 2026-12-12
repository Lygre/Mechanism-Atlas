import Foundation
import XCTest
@testable import AtlasCore

final class StudyResolverTests: XCTestCase {
    private struct Fixture {
        let atlas: Atlas
        let anatomy: AnatomyLibrary
        let kinetics: PharmacokineticsLibrary
        let molecules: MoleculeLibrary
        let resolver: StudyResolver

        init() throws {
            let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")
            atlas = try Atlas.load(directory: content)
            anatomy = try AnatomyLibrary(directory: content, atlas: atlas)
            kinetics = try PharmacokineticsLibrary(directory: content, atlas: atlas)
            molecules = try MoleculeLibrary(directory: content)
            let guide = try GuideLibrary(directory: content, atlas: atlas)
            resolver = StudyResolver(atlas: atlas, anatomy: anatomy, guide: guide, kinetics: kinetics, molecules: molecules)
        }
    }

    private static let edition = Result { try Fixture() }
    private let base = "mechanismatlas://v1/drug/"

    private func roundTrip(_ destination: StudyDestination) throws -> StudySnapshot {
        let resolver = try Self.edition.get().resolver
        let url = try XCTUnwrap(destination.url)
        XCTAssertEqual(try StudyDestination(url: url), destination)
        let study = try resolver.resolve(destination)
        XCTAssertEqual(try resolver.resolve(url), study)
        XCTAssertEqual(try resolver.resolve(XCTUnwrap(resolver.url(for: study))), study)
        return study
    }

    func testPublicContractAndAllTopics() throws {
        for path in [
            "albuterol",
            "albuterol/guide?target=28&row=3564",
            "albuterol/target?id=aut-beta2",
            "albuterol/target?id=aut-beta2&region=lung",
            "damgo/anatomy?layer=humanEffect",
            "metoprolol/organ?region=heart&layer=humanEffect",
            "propranolol/claim?id=aut-propranolol-atrial-camp",
            "caffeine/kinetics?profile=caffeine%2Fvolkow-2015&minutes=60",
            "metoprolol/molecule?group=aryloxypropanolamine"
        ] {
            let url = try XCTUnwrap(URL(string: base + path))
            let destination = try StudyDestination(url: url)
            XCTAssertEqual(destination.url?.absoluteString, url.absoluteString)
            _ = try roundTrip(destination)
        }
        for topic in StudyTopic.allCases {
            let study = try roundTrip(StudyDestination(drugID: "caffeine", location: .topic(topic)))
            XCTAssertEqual(study.topic, topic)
        }
    }

    func testGuideAndCuratedTargetHaveIndependentFocus() throws {
        let fixture = try Self.edition.get()
        let guide = try roundTrip(StudyDestination(drugID: "albuterol", location: .guide(target: "28")))
        XCTAssertEqual(guide.topic, .pathway)
        XCTAssertTrue(guide.guideExpanded && guide.isGuide)
        XCTAssertEqual(guide.guideTarget, "28")
        XCTAssertNil(guide.guideRow)
        XCTAssertNil(guide.focusedTarget)
        let row = try roundTrip(StudyDestination(drugID: "albuterol", location: .guide(target: "28", row: 3564)))
        XCTAssertEqual(row.guideRow, 3564)
        var map = try roundTrip(StudyDestination(drugID: "albuterol", location: .target("aut-beta2")))
        XCTAssertEqual(map.topic, .anatomy)
        XCTAssertEqual(map.layer, .targetDistribution)
        XCTAssertNil(map.guideTarget)
        XCTAssertEqual(map.focusedTarget, "aut-beta2")
        let step = try XCTUnwrap(fixture.atlas.pathwaySteps(for: "albuterol").first { $0.id == map.step })
        XCTAssertTrue(step.claims.contains { $0.id == "aut-albuterol-target-beta2" })
        map.topic = .pathway
        let shared = try fixture.resolver.resolve(XCTUnwrap(fixture.resolver.url(for: map)))
        XCTAssertEqual(shared.step, step.id)
        XCTAssertNil(shared.focusedTarget)
        let example = try XCTUnwrap(fixture.anatomy.entry(for: "cafedrine")?.targets.first)
        XCTAssertTrue(example.isExample)
        XCTAssertThrowsError(try fixture.resolver.resolve(StudyDestination(drugID: "cafedrine", location: .target(example.id))))
    }

    func testReaderPathIsScopedToOneDrugAndPublicLinksExposeOnlyCurrentPage() throws {
        let fixture = try Self.edition.get()
        let id = "propranolol"
        let claimID = "aut-propranolol-atrial-camp"
        let claim = try XCTUnwrap(fixture.atlas.trace(id).first { $0.id == claimID })
        let anchor = try XCTUnwrap(claim.evidence.first?.readerAnchor)
        var study = try roundTrip(.init(drugID: id, location: .citation(claim: claim.id, source: anchor)))
        XCTAssertEqual(study.readerAnchor, anchor)
        XCTAssertTrue(study.reading)
        XCTAssertEqual(study.readerPath, [.claim(claim.id)])
        study.readerPath.append(.node(claim.to))
        study.readerAnchor = claim.id
        XCTAssertEqual(fixture.resolver.restore(study), study)
        let link = try XCTUnwrap(fixture.resolver.url(for: study))
        let publicPage = try fixture.resolver.resolve(link)
        XCTAssertEqual(publicPage.readerPath, [.node(claim.to)])
        XCTAssertNil(publicPage.readerAnchor)
        XCTAssertFalse(link.absoluteString.contains(claim.id))
        study.readerPath.append(.claim("aut-albuterol-target-beta2"))
        let restored = try XCTUnwrap(fixture.resolver.restore(study))
        XCTAssertEqual(restored.readerPath, [.claim(claim.id), .node(claim.to)])
        XCTAssertNil(restored.readerAnchor)
        study.readerPath = [.claim("aut-albuterol-target-beta2")]
        XCTAssertEqual(fixture.resolver.restore(study)?.reading, false)
        let entry = try XCTUnwrap(fixture.anatomy.entry(for: id))
        let source = try XCTUnwrap(entry.reviewSources.first?.url)
        _ = try roundTrip(.init(drugID: id, location: .source(source)))
        let site = try XCTUnwrap(entry.sites(in: .humanEffect).first)
        _ = try roundTrip(.init(drugID: id, location: .site(site.region, site.layer, id: site.readerAnchor)))
    }

    func testSamplesNeverMoveBetweenStudiesOrRoutes() throws {
        let fixture = try Self.edition.get()
        let profiles = fixture.kinetics.profiles(for: "caffeine")
        let other = try XCTUnwrap(profiles.first { $0.id != "caffeine/volkow-2015" })
        var study = try roundTrip(.init(drugID: "caffeine", location: .kinetics(profile: "caffeine/volkow-2015", minutes: 60)))
        XCTAssertEqual(study.route, "Oral")
        XCTAssertEqual(study.minutes, 60)
        study.topic = .anatomy
        study.topic = .kinetics
        let data = try JSONEncoder().encode(study)
        let saved = try JSONDecoder().decode(StudySnapshot.self, from: data)
        XCTAssertEqual(fixture.resolver.restore(saved), study)
        study.selectProfile(other)
        XCTAssertEqual(study.profileID, other.id)
        XCTAssertNil(study.minutes)
        study.minutes = 60
        XCTAssertNil(fixture.resolver.restore(study)?.minutes)
        study.route = "Removed route"
        XCTAssertNil(fixture.resolver.restore(study)?.profileID)
        XCTAssertNil(fixture.resolver.restore(study)?.minutes)
    }

    func testRepeatedGroupsAndAtomsArePinnedToTheirModel() throws {
        let fixture = try Self.edition.get()
        let model = try fixture.molecules.molecule(for: "metoprolol")
        let ethers = model.features.filter { $0.key == "ether" }
        XCTAssertEqual(ethers.count, 2)
        XCTAssertEqual(Set(ethers.map(\.occurrenceID)).count, 2)
        for ether in ethers {
            let location = StudyLocation.group(key: ether.key, occurrence: ether.occurrenceID, fingerprint: model.fingerprint)
            var study = try roundTrip(.init(drugID: model.drugID, location: location))
            XCTAssertTrue(study.molecule.inspecting)
            XCTAssertEqual(study.molecule.occurrenceID, ether.occurrenceID)
            study.molecule.selectedAtom = ether.atoms.last
            study.molecule.spatial = false
            study.molecule.showingPanel = false
            study.molecule.camera.rotate(dx: 0.2, dy: 0.2)
            study.molecule.diagram.magnify(by: 2)
            study.molecule.diagram.pan(by: CGSize(width: 10, height: -12), in: CGSize(width: 200, height: 200),
                                       viewport: CGSize(width: 100, height: 100))
            let data = try JSONEncoder().encode(study)
            XCTAssertEqual(fixture.resolver.restore(try JSONDecoder().decode(StudySnapshot.self, from: data)), study)
            let shared = try fixture.resolver.resolve(XCTUnwrap(fixture.resolver.url(for: study)))
            XCTAssertEqual(shared.molecule.selectedAtom, ether.atoms.last)
            XCTAssertEqual(shared.molecule.occurrenceID, ether.occurrenceID)
            XCTAssertEqual(shared.molecule.camera, MoleculeCamera())
            XCTAssertTrue(shared.molecule.showingPanel)
            study.molecule.fingerprint = "previous-edition"
            XCTAssertNil(fixture.resolver.restore(study)?.molecule.selectedAtom)
        }
        _ = try roundTrip(.init(drugID: model.drugID, location: .atom(index: 0, fingerprint: model.fingerprint)))
        for location in [
            StudyLocation.group(key: "ether"),
            .group(key: "ether", occurrence: ethers[0].occurrenceID, fingerprint: "wrong"),
            .group(key: "ether", occurrence: "missing", fingerprint: model.fingerprint),
            .atom(index: model.atoms.count, fingerprint: model.fingerprint),
            .atom(index: 0, fingerprint: "wrong"),
            .member(index: 1, key: "ether", occurrence: ethers[0].occurrenceID, fingerprint: model.fingerprint)
        ] {
            XCTAssertThrowsError(try fixture.resolver.resolve(StudyDestination(drugID: model.drugID, location: location)))
        }
    }

    func testDamagedCameraValuesResetWithoutDroppingTheValidSelection() throws {
        let resolver = try Self.edition.get().resolver
        let selected = try resolver.resolve(StudyDestination(drugID: "metoprolol",
                                                            location: .group(key: "aryloxypropanolamine")))
        var saved = selected
        saved.molecule.camera = try JSONDecoder().decode(MoleculeCamera.self,
            from: Data(#"{"yaw":1,"pitch":100,"zoom":12}"#.utf8))
        saved.molecule.diagram = try JSONDecoder().decode(DiagramCamera.self,
            from: Data(#"{"zoom":2,"offset":[5,-3]}"#.utf8))
        XCTAssertEqual(resolver.restore(saved), selected)
    }

    func testInvalidOrAmbiguousLinksFailBeforeNavigation() throws {
        let resolver = try Self.edition.get().resolver
        let invalid = [
            "mechanismatlas://v2/drug/albuterol", "mechanismatlas://x@v1/drug/albuterol",
            "mechanismatlas://v1:10/drug/albuterol", "https://v1/drug/albuterol",
            "mechanismatlas://v1/new/albuterol", "mechanismatlas://v1/drug//albuterol"
        ] + [
            "albuterol/", "albuterol/unsupported", "albuterol?favorite=true", "unlisted",
            "albuterol#claim", "albuterol%2Fguide", "albuterol/guide/row?target=28",
            "albuterol/guide?target=28&target=29", "albuterol/guide?target=28&%74arget=28",
            "albuterol/guide?target=28&row=3715", "albuterol/guide?row=3564", "albuterol/guide?target=28&row=-1",
            "albuterol/guide?target=28&row=3564&row=3564", "albuterol/guide?target=28&row",
            "albuterol/target?id=aut-beta2&row=3564", "albuterol/target?id=removed",
            "albuterol/target?id=aut-beta2&region=arm", "albuterol/anatomy?layer=unlisted",
            "albuterol/pathway?stage=Signaling&branch=missing", "albuterol/pathway?stage=Target&endpoint=missing",
            "albuterol/organ?region=heart", "albuterol/organ?region=arm&layer=humanEffect",
            "albuterol/organ?region=heart&layer=humanEffect&site=missing",
            "albuterol/claim?id=aut-propranolol-atrial-camp", "albuterol/claim?id=aut-albuterol-target-beta2&source=gone",
            "albuterol/node?id=unlisted", "albuterol/source?url=https%3A%2F%2Fexample.org",
            "albuterol/kinetics?profile=caffeine%2Fvolkow-2015", "caffeine/kinetics?minutes=60",
            "caffeine/kinetics?profile=caffeine%2Fvolkow-2015&minutes=60.1",
            "caffeine/kinetics?profile=caffeine%2Fvolkow-2015&minutes=NaN",
            "caffeine/molecule?atom=0", "metoprolol/molecule?group=ether&occurrence=1",
            "metoprolol/molecule?group=ether&atom=2&model=123", "metoprolol/molecule?atom=-1&model=abc"
        ].map { base + $0 }
        for text in invalid {
            let url = try XCTUnwrap(URL(string: text))
            XCTAssertThrowsError(try resolver.resolve(url), text)
        }
    }

    func testResumptionKeepsValidTopicsWhenAnotherRecordWasRemoved() throws {
        let fixture = try Self.edition.get()
        let resolver = fixture.resolver
        let id = "propranolol"
        let step = try XCTUnwrap(fixture.atlas.pathwaySteps(for: id).first { $0.id.stage == .signaling })
        let branch = try XCTUnwrap(step.id.branch)
        var study = try roundTrip(.init(drugID: id, location: .step(step.id, branch: branch)))
        study.region = .heart
        study.system = .cardiovascular
        study.closeUp = true
        study.guideTarget = "28"
        study.guideExpanded = true
        study.guideRow = 3564 // belongs to albuterol
        study.siteAnchor = "removed"
        study.focusedTarget = "removed"
        study.molecule.selectedAtom = -1
        let saved = try JSONDecoder().decode(StudySnapshot.self, from: JSONEncoder().encode(study))
        let restored = try XCTUnwrap(resolver.restore(saved))
        XCTAssertEqual(restored.region, .heart)
        XCTAssertEqual(restored.system, .cardiovascular)
        XCTAssertTrue(restored.closeUp)
        XCTAssertEqual(restored.step, step.id)
        XCTAssertEqual(restored.branch, branch)
        XCTAssertNil(restored.guideRow)
        XCTAssertNil(restored.siteAnchor)
        XCTAssertNil(restored.focusedTarget)
        XCTAssertNil(restored.molecule.selectedAtom)
        XCTAssertNil(resolver.restore(StudySnapshot(drugID: "removed")))
    }
}
