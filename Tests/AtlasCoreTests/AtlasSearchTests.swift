import Foundation
import XCTest
@testable import AtlasCore

final class AtlasSearchTests: XCTestCase {
    // Share the immutable, real edition as the app does. The benchmark times
    // index construction separately from decoding and validating the catalog.
    private struct Fixture {
        let atlas: Atlas
        let anatomy: AnatomyLibrary
        let guide: GuideLibrary
        let kinetics: PharmacokineticsLibrary
        let molecules: MoleculeLibrary
        let research: ResearchLibrary
        let index: AtlasSearchIndex

        init() throws {
            let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")
            atlas = try Atlas.load(directory: directory)
            anatomy = try AnatomyLibrary(directory: directory, atlas: atlas)
            guide = try GuideLibrary(directory: directory, atlas: atlas)
            kinetics = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
            molecules = try MoleculeLibrary(directory: directory)
            research = try ResearchLibrary(directory: directory, atlas: atlas)
            let start = ContinuousClock.now
            index = AtlasSearchIndex(atlas: atlas, anatomy: anatomy, guide: guide,
                                     kinetics: kinetics, molecules: molecules, research: research)
            print("Atlas search index built in \(start.duration(to: .now))")
        }
    }
    private static let fixture = Result { try Fixture() }

    func testCoverageOfBundledEdition() throws {
        let library = try Self.fixture.get()
        let index = library.index
        var filter = CoverageFilter()
        XCTAssertEqual(index.drugIDs().count, 990)
        for (requirement, count) in [(CoverageRequirement.guide, 320), (.organLesson, 48), (.kinetics, 375),
                                     (.fullADME, 139), (.measuredSamples, 2)] {
            filter.requirements = [requirement]
            XCTAssertEqual(index.drugIDs(filter: filter).count, count, requirement.title)
        }
        let series = index.drugIDs(filter: filter)
        XCTAssertEqual(series, ["caffeine", "naloxone"])
        XCTAssertEqual(series.flatMap { library.kinetics.profiles(for: $0) }.compactMap(\.series).count, 4)
        filter.requirements = [.guide, .organLesson, .fullADME]
        XCTAssertEqual(index.drugIDs(filter: filter).count, 34)
        let indexOnly = try XCTUnwrap(library.atlas.sortedDrugs.first {
            Set(library.kinetics.profiles(for: $0.id).map(\.kind)) == [.index]
        })
        filter.requirements = [.kinetics]
        XCTAssertTrue(index.drugIDs(filter: filter).contains(indexOnly.id))
        XCTAssertFalse(series.contains(indexOnly.id))
        filter.requirements = [.fullADME]
        XCTAssertFalse(index.drugIDs(filter: filter).contains(indexOnly.id))
    }

    func testFilterScopeAlternativesAndPersonalData() throws {
        let library = try Self.fixture.get()
        let index = library.index
        var filter = CoverageFilter()
        filter.targets = ["aut-beta2"]
        filter.guideTargets = ["28"]
        XCTAssertEqual(index.drugIDs(filter: filter),
                       library.anatomy.drugIDs(target: "aut-beta2").union(library.guide.drugIDs(for: "28")))
        filter.regions = [.lung, .heart]
        filter.layers = [.humanEffect]
        filter.collections = ["Autonomic Drugs", "Opioids"]
        filter.requirements = [.favorites, .guide]
        let favoriteIDs: Set<String> = ["albuterol", "damgo", "unknown"]
        XCTAssertEqual(index.drugIDs(filter: filter, favorites: favoriteIDs), ["albuterol"])
        XCTAssertTrue(index.drugIDs(filter: filter, favorites: favoriteIDs, scope: ["damgo"]).isEmpty)
        XCTAssertTrue(index.search("ADRB1", filter: filter).isEmpty)
        let unfiltered = try XCTUnwrap(index.search("ADRB1").first { $0.id == "guide-28" })
        XCTAssertEqual(index.matches(in: unfiltered, filter: filter, favorites: favoriteIDs).map(\.drugID), ["albuterol"])
        let hits = index.search("ADRB1", filter: filter, favorites: favoriteIDs)
        XCTAssertEqual(hits.first { $0.id == "guide-28" }?.drugIDs, ["albuterol"])
        XCTAssertTrue(hits.allSatisfy { !$0.matches.isEmpty && $0.drugIDs == ["albuterol"] })
        filter = .init()
        XCTAssertTrue(filter.isEmpty)
        XCTAssertEqual(index.drugIDs(filter: filter, scope: ["damgo"]), ["damgo"])
        filter.requirements = [.humanFindings]
        XCTAssertFalse(index.drugIDs(filter: filter).contains("damgo"))
        filter.requirements = []
        filter.layers = [.humanEffect]
        filter.regions = [.eye]
        XCTAssertEqual(index.drugIDs(filter: filter), library.anatomy.drugIDs(region: .eye, layer: .humanEffect))
        XCTAssertFalse(index.drugIDs(filter: filter).contains("damgo"))
    }

    func testRankingAliasesAndEmptyQueries() throws {
        let index = try Self.fixture.get().index
        for query in ["", "   \n", "---", "no such observation anywhere"] {
            XCTAssertTrue(index.search(query).isEmpty)
        }
        for (query, id) in [("salbutamol", "albuterol"), (" MK-801 ", "dizocilpine"),
                            ("N02AB02", "meperidine"), ("morphine", "morphine")] {
            let hits = index.search(query)
            let first = try XCTUnwrap(hits.first)
            XCTAssertEqual(first.id, "drug-" + id)
            XCTAssertEqual(first.matches.first?.destination, StudyDestination(drugID: id))
            XCTAssertEqual(Set(hits.map(\.id)).count, hits.count)
            XCTAssertEqual(hits.map(\.id), index.search(query).map(\.id))
        }
        XCTAssertEqual(index.search("salbutamol").first?.explanation, "Alias · Salbutamol")
        let forms = index.search("ketamine").filter { $0.kind == .drug }.flatMap(\.drugIDs)
        XCTAssertTrue(Set(["ketamine", "esketamine", "arketamine"]).isSubset(of: forms))
    }

    func testTargetDirectoriesAndAssayRowsRetainTheirOwnIdentity() throws {
        let index = try Self.fixture.get().index
        for query in ["ADRB2", "beta-2", "β₂"] {
            let matches = index.search(query)
            let target = try XCTUnwrap(matches.first { $0.id == "target-aut-beta2" })
            XCTAssertEqual(target.matches.first { $0.drugID == "albuterol" }?.destination.location, .target("aut-beta2"))
            XCTAssertFalse(target.drugIDs.contains("proxodolol"))
            XCTAssertTrue(matches.contains { $0.id == "guide-29" })
        }
        let hits = index.search("ADRB1")
        XCTAssertFalse(hits.contains { $0.id == "target-aut-beta" })
        let examples: Set<String> = ["cafedrine", "cyclopentamine", "bietaserpine", "guanoclor", "guanazodine", "methoserpidine"]
        for target in hits.filter({ $0.kind == .target }) { XCTAssertTrue(target.drugIDs.isDisjoint(with: examples)) }
        let group = try XCTUnwrap(hits.first { $0.id == "guide-28" })
        XCTAssertEqual(group.matches.first { $0.drugID == "albuterol" }?.destination.location, .guide(target: "28"))
        let records = hits.filter { $0.kind == .assay && $0.drugIDs.contains("albuterol") }
        XCTAssertEqual(Set(records.map(\.id)), ["assay-3564", "assay-3565"])
        XCTAssertEqual(records.first { $0.id == "assay-3564" }?.matches.first?.destination.location,
                       .guide(target: "28", row: 3564))
        let region = try XCTUnwrap(index.search("airways").first { $0.id == "region-lung-humanEffect" })
        XCTAssertTrue(region.drugIDs.contains("albuterol"))
        XCTAssertEqual(region.matches.first?.destination.location, .organ(.lung, .humanEffect))
    }

    func testClaimChallengeAndSourceScope() throws {
        let library = try Self.fixture.get()
        let index = library.index
        let claimID = "aut-propranolol-atrial-camp"
        let claim = try XCTUnwrap(library.atlas.claims[claimID])
        let evidence = try XCTUnwrap(claim.evidence.first)
        let source = try XCTUnwrap(library.atlas.sources[evidence.source])
        let hit = try XCTUnwrap(index.search(evidence.result).first { $0.kind == .claim })
        XCTAssertEqual(hit.matches.first?.destination, StudyDestination(drugID: "propranolol", location: .claim(claimID)))
        let paper = try XCTUnwrap(index.search(source.title).first { $0.kind == .source })
        XCTAssertTrue(paper.matches.contains { $0.drugID == "propranolol" &&
            $0.destination.location == .citation(claim: claimID, source: evidence.readerAnchor) })
        var filter = CoverageFilter()
        filter.requirements = [.challenged]
        XCTAssertTrue(index.drugIDs(filter: filter).contains("bupropion"))
        let claims = index.search("ad-bupropion", filter: filter).filter { $0.kind == .claim }
        XCTAssertEqual(claims.map(\.id), ["claim-bupropion-ad-bupropion-dopamine"])
    }

    func testDirectSearchDestinationsResolveTheirOwnRecords() throws {
        let library = try Self.fixture.get()
        let resolver = StudyResolver(atlas: library.atlas, anatomy: library.anatomy, guide: library.guide,
                                     kinetics: library.kinetics, molecules: library.molecules)
        func resolve(_ query: String, _ id: String, drug: String = "albuterol") throws -> StudySnapshot {
            let hit = try XCTUnwrap(library.index.search(query).first { $0.id == id })
            let match = try XCTUnwrap(hit.matches.first { $0.drugID == drug })
            let snapshot = try resolver.resolve(match.destination)
            XCTAssertEqual(snapshot.drugID, drug)
            XCTAssertEqual(try resolver.resolve(XCTUnwrap(match.destination.url)), snapshot)
            return snapshot
        }
        let guide = try resolve("ADRB1", "guide-28")
        XCTAssertEqual(guide.topic, .pathway)
        XCTAssertTrue(guide.guideExpanded)
        XCTAssertEqual(guide.guideTarget, "28")
        XCTAssertEqual(try resolve("3564", "assay-3564").guideRow, 3564)
        let pathway = try resolve("β₂", "target-aut-beta2")
        XCTAssertEqual(pathway.topic, .anatomy)
        XCTAssertEqual(pathway.focusedTarget, "aut-beta2")
        let step = library.atlas.pathwaySteps(for: "albuterol").first { $0.id == pathway.step }
        XCTAssertTrue(step?.claims.contains { $0.id == "aut-albuterol-target-beta2" } == true)
        let anatomy = try XCTUnwrap(library.anatomy.entry(for: "albuterol"))
        let site = try XCTUnwrap(anatomy.sites(in: .humanEffect).first)
        let finding = try resolve(site.detail, "finding-albuterol-" + site.readerAnchor)
        XCTAssertEqual(finding.siteAnchor, site.readerAnchor)
        XCTAssertEqual(finding.region, site.region)
        let lesson = try XCTUnwrap(anatomy.lessons[.lung])
        XCTAssertEqual(try resolve(lesson.signaling, "finding-albuterol-lesson-lung").region, .lung)
        let sample = try resolve("60 min", "finding-caffeine/volkow-2015/60.0", drug: "caffeine")
        XCTAssertEqual(sample.profileID, "caffeine/volkow-2015")
        XCTAssertEqual(sample.minutes, 60)
        let key = "aryloxypropanolamine"
        let model = try resolve(key, "group-" + key, drug: "metoprolol")
        XCTAssertTrue(model.molecule.inspecting)
        XCTAssertNotNil(model.molecule.occurrenceID)
    }

    func testSupersededWorkReturnsNoRows() async throws {
        let index = try Self.fixture.get().index
        let old = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return index.search("a")
        }
        let stale = await old.value
        XCTAssertTrue(stale.isEmpty)
        XCTAssertEqual(index.search("salbutamol").first?.id, "drug-albuterol")
    }

    func testMolecularOccurrencesAndMissingAssets() throws {
        let library = try Self.fixture.get()
        let molecule = try library.molecules.molecule(for: "metoprolol")
        for key in ["aryloxypropanolamine", "ether"] {
            let hit = try XCTUnwrap(library.index.search(key).first { $0.id == "group-" + key })
            let matches = hit.matches.filter { $0.drugID == "metoprolol" }
            XCTAssertEqual(Set(matches.map(\.id)).count, key == "ether" ? 2 : 1)
            for feature in molecule.features where feature.key == key {
                XCTAssertTrue(matches.contains {
                    $0.destination.location == .group(key: key, occurrence: feature.occurrenceID,
                                                      fingerprint: molecule.fingerprint)
                })
            }
        }
        let missing = try MoleculeLibrary(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        XCTAssertThrowsError(try missing.validate(drugIDs: Set(library.atlas.drugs.keys)))
        XCTAssertNil(missing.searchFeatures(for: "metoprolol", identity: molecule.inchiKey))
        XCTAssertThrowsError(try missing.molecule(for: "metoprolol"))
    }

    func testRepresentativeQueries() throws {
        let index = try Self.fixture.get().index
        for query in ["ADRB1", "salbutamol", "airways", "aryloxypropanolamine", "morphine"] {
            let count = index.search(query).count
            XCTAssertGreaterThan(count, 0)
            let samples = (0..<7).map { _ in
                let start = ContinuousClock.now
                let hits = index.search(query)
                let duration = start.duration(to: .now)
                XCTAssertEqual(hits.count, count)
                return duration
            }
            print("Atlas search \(query): \(count) results, median of 7 warm queries \(samples.sorted()[3])")
        }
    }
}
