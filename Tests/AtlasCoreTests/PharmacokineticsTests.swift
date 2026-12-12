import Foundation
import XCTest
@testable import AtlasCore

final class PharmacokineticsTests: XCTestCase {
    private let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testStudyDataContainsOnlyMeasuredSamples() throws {
        let atlas = try Atlas.load(directory: directory)
        let library = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
        let caffeine = try XCTUnwrap(library.profiles(for: "caffeine").first { $0.series != nil })
        XCTAssertEqual(caffeine.route, "Oral")
        XCTAssertEqual(caffeine.kind, .study)
        XCTAssertTrue(caffeine.source.url.absoluteString.contains("PMC4462609"))
        let series = try XCTUnwrap(caffeine.series)
        XCTAssertEqual(series.unit, "μg/mL")
        XCTAssertEqual(series.samples.map(\.minutes), [30, 60, 120])
        XCTAssertEqual(series.samples.map(\.value), [4.7, 5.2, 4.8])
        XCTAssertEqual(series.samples.map(\.variability), [2.0, 1.0, 0.6])
        XCTAssertFalse(series.samples.contains { $0.value == 0 })
        XCTAssertTrue(caffeine.findings.contains { $0.phase == .effect })
        XCTAssertFalse(caffeine.findings.contains { $0.phase == .halfLife })
        for drug in atlas.sortedDrugs {
            for profile in library.profiles(for: drug.id) {
                XCTAssertEqual(profile.drugID, drug.id)
                XCTAssertTrue(profile.series == nil || profile.kind == .study)
                XCTAssertFalse(profile.population.isEmpty)
                XCTAssertFalse(profile.formulation.isEmpty)
                XCTAssertTrue(profile.findings.allSatisfy { !$0.locator.isEmpty })
            }
        }
    }

    func testFormulationsAndMoleculesStayIndependent() throws {
        let atlas = try Atlas.load(directory: directory)
        let library = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
        XCTAssertGreaterThan(library.coveredDrugCount, 240)
        let morphine = library.profiles(for: "morphine")
        XCTAssertTrue(morphine.contains { $0.route == "Oral" })
        XCTAssertTrue(morphine.contains { $0.route == "Intravenous" })
        let oral = try XCTUnwrap(morphine.first { $0.kind == .label && $0.route == "Oral" })
        XCTAssertTrue(Set(oral.findings.map(\.phase)).isSuperset(of: [.absorption, .distribution, .metabolism, .elimination]))
        let diazepam = library.profiles(for: "diazepam")
        XCTAssertTrue(diazepam.allSatisfy { !$0.formulation.localizedCaseInsensitiveContains("medazepam") })
        XCTAssertTrue(library.profiles(for: "damgo").isEmpty)
        XCTAssertTrue(library.profiles(for: "unknown").isEmpty)
    }

    func testLabelsKeepParentAndMetaboliteMeasurementsSeparate() throws {
        let atlas = try Atlas.load(directory: directory)
        let library = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
        let capsule = try XCTUnwrap(library.profiles(for: "lisdexamfetamine").first)
        XCTAssertEqual(capsule.kind, .label)
        XCTAssertEqual(capsule.findings.filter { $0.phase == .peak }.compactMap(\.time),
                       ["About 1 h", "About 3.5 h"])
        let halfLives = capsule.findings.filter { $0.phase == .halfLife }
        XCTAssertEqual(halfLives.compactMap(\.time), ["Under 1 h", "8.6–9.5 h"])
        XCTAssertTrue(halfLives.last?.detail.contains("Dextroamphetamine") == true)
        XCTAssertNil(capsule.series)
        XCTAssertEqual(Set(library.profiles(for: "methylnaltrexone").map(\.route)), ["Oral", "Subcutaneous"])
        XCTAssertEqual(Set(library.profiles(for: "methylphenidate").map(\.route)), ["Oral", "Transdermal"])
        let ethanol = library.profiles(for: "ethanol")
        XCTAssertEqual(Set(ethanol.map(\.route)), ["Oral", "Intravenous"])
        XCTAssertTrue(ethanol.allSatisfy { $0.series == nil })
        for drug in ["pentobarbital", "dimefline"] {
            let urinary = try XCTUnwrap(library.profiles(for: drug).first)
            XCTAssertEqual(urinary.route, "Oral")
            XCTAssertTrue(urinary.findings.contains { $0.phase == .recovery })
            XCTAssertFalse(urinary.findings.contains { $0.phase == .peak || $0.phase == .halfLife })
            XCTAssertNil(urinary.series)
        }
    }

    func testNasalStudiesDoNotPoolTimePointsOrUseSummaryPeaks() throws {
        let atlas = try Atlas.load(directory: directory)
        let library = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
        let profiles = library.profiles(for: "naloxone")
        let nasal = profiles.filter { $0.route == "Nasal" }
        XCTAssertEqual(nasal.count, 2)
        XCTAssertEqual(nasal.first?.series?.samples.map(\.minutes), [2, 4, 6, 8, 10, 15])
        XCTAssertEqual(nasal.first?.series?.samples.map(\.value), [0.725, 3.84, 6.87, 8.07, 9.64, 10.7])
        XCTAssertEqual(nasal.last?.series?.samples.map(\.value), [0.635, 3.58, 5.87, 8.32, 9.68, 10.2])
        XCTAssertEqual(profiles.first { $0.route == "Intramuscular" }?.series?.samples.first?.minutes, 4)
        XCTAssertNil(profiles.first { $0.route == "Intravenous" }?.series)
    }

    func testProductLabelsPreservePharmacogeneticsAndAdministrationRoutes() throws {
        let atlas = try Atlas.load(directory: directory)
        let library = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
        let profile = try XCTUnwrap(library.profiles(for: "atomoxetine").first)
        XCTAssertEqual(profile.kind, .label)
        let intervals = profile.findings.filter { $0.phase == .halfLife }
        XCTAssertEqual(intervals.compactMap(\.time), ["5.2 h", "21.6 h"])
        XCTAssertTrue(intervals.last?.detail.contains("poor metabolizers") == true)
        let all = atlas.sortedDrugs.flatMap { library.profiles(for: $0.id) }
        let adme: Set<KineticPhase> = [.absorption, .distribution, .metabolism, .elimination]
        let complete = all.filter { Set($0.findings.map(\.phase)).isSuperset(of: adme) }
        XCTAssertGreaterThanOrEqual(Set(complete.map(\.drugID)).count, 100)
        let keys = all.map { [$0.drugID, $0.route, $0.formulation] }
        XCTAssertEqual(Set(keys).count, all.count)
    }

    func testReleaseGateRejectsMislabeledOrIncompleteStudies() throws {
        let atlas = try Atlas.load(directory: directory)
        let initial = try Data(contentsOf: directory.appendingPathComponent("kinetics.json"))
        let profiles = try XCTUnwrap(JSONSerialization.jsonObject(with: initial) as? [[String: Any]])
        let coffee = try XCTUnwrap(profiles.first { $0["series"] != nil })
        func check(_ items: [[String: Any]]) throws {
            _ = try PharmacokineticsLibrary(data: JSONSerialization.data(withJSONObject: items), atlas: atlas)
        }
        var indexed = try XCTUnwrap(profiles.first { $0["kind"] as? String == "index" })
        try check([indexed])
        indexed["findings"] = [["phase": "peak", "time": "2 h", "detail": "Unverified", "locator": "FRDB"]]
        XCTAssertThrowsError(try check([indexed]))
        var product = try XCTUnwrap(profiles.first { $0["kind"] as? String == "label" })
        product["source"] = coffee["source"]
        XCTAssertThrowsError(try check([product]))
        try check([coffee])
        XCTAssertThrowsError(try check([coffee, coffee]))
        for (key, replacement) in [("drugID", "missing"), ("route", " "), ("kind", "label"), ("population", "")] {
            var test = coffee
            test[key] = replacement
            XCTAssertThrowsError(try check([test]))
        }
        var study = coffee
        var series = try XCTUnwrap(study["series"] as? [String: Any])
        let samples = try XCTUnwrap(series["samples"] as? [[String: Any]])
        for invalid in [Array(samples.reversed()), [], [samples[0], samples[0]], [["value": -1, "minutes": 1], samples[0]]] {
            series["samples"] = invalid
            study["series"] = series
            XCTAssertThrowsError(try check([study]))
        }
    }
}
