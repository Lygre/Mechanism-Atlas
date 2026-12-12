import XCTest
@testable import AtlasCore

final class AtlasTests: XCTestCase {
    func fixture(sharedRefs: [String] = ["shared-step"], sourceID: String = "study") throws -> Atlas {
        let evidence = Evidence(source: sourceID, locator: "Figure 2", system: "cultured cells",
                                measure: "agonist response", result: "attenuated", stance: .supports, directness: .direct)
        func claim(_ id: String, _ from: String, _ to: String, _ branch: String, _ stage: Stage, event: String? = nil) -> Claim {
            Claim(id: id, from: from, predicate: "reduces", to: to, branch: branch, scope: "Study preparation",
                  rationale: "Measured under stimulation.", event: event, stage: stage, strength: .limited, evidence: [evidence])
        }
        let drugIDs = ["first", "second"]
        let edition = Edition(version: "test", date: "2026-12-10", packs: ["test"], collections: [
            CollectionGuide(name: "Autonomic Drugs", symbol: "heart", question: "What changes?", featured: drugIDs, required: drugIDs)])
        let nodes = Dictionary(uniqueKeysWithValues: ["target", "blockade", "signal", "airway"].map {
            ($0, AtlasNode(name: $0, kind: "Event", definition: "Example entity."))
        })
        let drugs = drugIDs.map { id in
            var own = [claim(id + "-binding", id, "target", "Receptor pharmacology", .target, event: "blockade")]
            if id == "first" { own.append(claim("airway-step", id, "airway", "Airway", .tissue)) }
            return Drug(id: id, name: id.capitalized, role: "Example", summary: "Fixture substance",
                        aliases: [id + " alias"], collections: ["Autonomic Drugs"], claims: own, sharedClaims: sharedRefs)
        }
        let pack = ContentPack(sources: ["study": Source(title: "Study", url: URL(string: "https://example.org/study")!)],
                               nodes: nodes, drugs: drugs, shared: [claim("shared-step", "blockade", "signal", "Cardiac", .signaling)])
        return try Atlas(edition: edition, packs: [pack])
    }

    func testSharedStepHasOneIdentityAndBindingKeepsItsOwnEvidence() throws {
        let atlas = try fixture()
        let shared = atlas.compare("first", "second").first { $0.branch == "Cardiac" }
        XCTAssertEqual(shared?.left.map(\.id), ["shared-step"])
        XCTAssertEqual(shared?.right.map(\.id), ["shared-step"])
        XCTAssertEqual(atlas.claims.count, 4)
        XCTAssertEqual(atlas.related(to: "blockade").map(\.id), ["first-binding","second-binding","shared-step"])
        XCTAssertEqual(atlas.claims["first-binding"]?.event, "blockade")
        XCTAssertEqual(atlas.claims["shared-step"]?.from, "blockade")
    }

    func testSingleDrugPathwayKeepsItsAuthoredEdgesAndGaps() throws {
        let atlas = try fixture()
        let groups = atlas.pathway(for: "second")
        XCTAssertEqual(Set(groups.flatMap(\.left).map(\.id)), ["second-binding", "shared-step"])
        XCTAssertTrue(groups.allSatisfy { $0.right.isEmpty })
        XCTAssertFalse(groups.contains { $0.stage == .clinical })
        XCTAssertFalse(groups.contains { $0.stage == .tissue })

        let steps = atlas.pathwaySteps(for: "second")
        XCTAssertEqual(steps.map(\.id.stage), Stage.allCases)
        let missing = try XCTUnwrap(steps.first { $0.id.stage == .clinical })
        XCTAssertNil(missing.id.endpoint)
        XCTAssertTrue(missing.left.isEmpty)
        let receptor = try XCTUnwrap(atlas.claims["second-binding"])
        XCTAssertEqual(atlas.continuations(of: receptor, for: "second").map(\.id), ["shared-step"])
        let pair = atlas.pathwaySteps(for: "first", alongside: "second", branch: "Airway")
        let tissue = try XCTUnwrap(pair.first { $0.id.stage == .tissue })
        XCTAssertEqual(tissue.left.map(\.id), ["airway-step"])
        XCTAssertTrue(tissue.right.isEmpty)
    }

    func testUnmatchedBranchSurvivesSwapAndAliasSearch() throws {
        let atlas = try fixture()
        let group = try XCTUnwrap(atlas.compare("first", "second").first { $0.branch == "Airway" })
        XCTAssertTrue(group.right.isEmpty)
        XCTAssertEqual(atlas.compare("second", "first").first { $0.branch == "Airway" }?.right.map(\.id), ["airway-step"])
        XCTAssertEqual(atlas.search("SeCoNd AliAs", in: "Autonomic Drugs").map(\.id), ["second"])
    }

    func testRejectsUnknownSourceAndReferencesToUnreviewedSharedSteps() {
        XCTAssertThrowsError(try fixture(sourceID: "missing"))
        XCTAssertThrowsError(try fixture(sharedRefs: ["missing"]))
        XCTAssertThrowsError(try fixture(sharedRefs: ["shared-step", "shared-step"]))
    }
}
