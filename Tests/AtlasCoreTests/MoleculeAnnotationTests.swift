import Foundation
import XCTest
@testable import AtlasCore

final class MoleculeAnnotationTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testDrawingIndicesAreBijectionsAndEveryBondOfAFeatureHasTwoMembers() throws {
        let library = try MoleculeLibrary(directory: content)
        let folder = content.appendingPathComponent("Molecules/Models")
        let models = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        XCTAssertEqual(models.count, 990)
        for file in models {
            let model = try library.molecule(for: file.deletingPathExtension().lastPathComponent)
            XCTAssertEqual(Set(model.positions.map(\.drawingIndex)), Set(model.atoms.indices), model.drugID)
            XCTAssertEqual(model.features.isEmpty, model.drugID == "xenon", model.drugID)
            if model.drugID != "xenon" {
                XCTAssertEqual(Set(model.features.flatMap(\.atoms)), Set(model.atoms.indices), model.drugID)
            }
            for group in model.features {
                for index in group.bonds {
                    let bond = model.bonds[index]
                    XCTAssertTrue(group.atoms.contains(bond.start))
                    XCTAssertTrue(group.atoms.contains(bond.end))
                }
                if group.kind == .ring { XCTAssertEqual(group.atoms.count, group.bonds.count) }
            }
        }
    }

    func testOverlapsHaveDistinctMembershipsAndOccurrenceSpecificEvidence() throws {
        let library = try MoleculeLibrary(directory: content)
        let morphine = try library.molecule(for: "morphine")
        XCTAssertNotEqual(morphine.positions.map(\.drawingIndex), Array(morphine.atoms.indices))
        let phenol = try XCTUnwrap(morphine.features.first { $0.key == "phenol" })
        let carbon = try XCTUnwrap(phenol.atoms.first { morphine.atoms[$0].element == "C" })
        XCTAssertTrue(morphine.positions[carbon].aromatic)
        let keys = Set(morphine.features(at: carbon).map(\.key))
        XCTAssertTrue(keys.isSuperset(of: ["benzene", "phenol", "morphinan"]))
        XCTAssertNotNil(phenol.relevance)
        XCTAssertNil(morphine.features.first { $0.key == "benzene" }?.relevance)
        XCTAssertTrue(morphine.features(at: -1).isEmpty)
        let remifentanil = try library.molecule(for: "remifentanil")
        let esters = remifentanil.features.filter { $0.key == "methylEster" }
        XCTAssertEqual(esters.count, 2)
        let relevant = try XCTUnwrap(remifentanil.features.first { $0.key == "propanoate" })
        XCTAssertEqual(esters.filter { $0.atoms == relevant.atoms }.count, 1)
        XCTAssertEqual(relevant.relevance?.url.host, "dailymed.nlm.nih.gov")
    }

    func testAtomIndicesAndHashMismatchesRejectUnsafeAnnotations() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = root.appendingPathComponent("Molecules")
        defer { try? FileManager.default.removeItem(at: root) }
        let annotation = "Annotations/morphine.json"
        for path in ["Glossary.json", "Depictions/morphine.png", "Models/morphine.json", annotation] {
            let destination = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: content.appendingPathComponent("Molecules/" + path), to: destination)
        }
        let library = try MoleculeLibrary(directory: root)
        XCTAssertNoThrow(try library.molecule(for: "morphine"))
        let url = folder.appendingPathComponent(annotation)
        let data = try Data(contentsOf: url)
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for field in ["atoms", "bonds"] {
            var corrupt = original
            var groups = try XCTUnwrap(corrupt["groups"] as? [[String: Any]])
            groups[0][field] = [9999]
            corrupt["groups"] = groups
            try JSONSerialization.data(withJSONObject: corrupt).write(to: url)
            XCTAssertThrowsError(try library.molecule(for: "morphine"))
        }
        var corrupt = original
        var positions = try XCTUnwrap(corrupt["positions"] as? [[String: Any]])
        positions[0] = positions[1]
        corrupt["positions"] = positions
        try JSONSerialization.data(withJSONObject: corrupt).write(to: url)
        XCTAssertThrowsError(try library.molecule(for: "morphine"))
        try data.write(to: url)
        try Data("unrelated".utf8).write(to: folder.appendingPathComponent("Depictions/morphine.png"))
        XCTAssertThrowsError(try library.molecule(for: "morphine"))
    }
}
