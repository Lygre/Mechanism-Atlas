import Foundation
import ImageIO
import XCTest
@testable import AtlasCore

final class MoleculeTests: XCTestCase {
    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Content")

    func testAllSubstancesHaveDecodableDepictionsAndValidGeometry() throws {
        let atlas = try Atlas.load(directory: content)
        let library = try MoleculeLibrary(directory: content)
        try library.validate(drugIDs: Set(atlas.drugs.keys))
        for drug in atlas.sortedDrugs {
            let molecule = try library.molecule(for: drug.id)
            XCTAssertEqual(molecule.name, drug.name)
            let source = try XCTUnwrap(CGImageSourceCreateWithURL(molecule.depictionURL as CFURL, nil), drug.id)
            let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil), drug.id)
            XCTAssertGreaterThanOrEqual(image.width, 640)
            XCTAssertGreaterThanOrEqual(image.height, 400)
        }
    }

    func testMixturesPreserveParentIdentityAndRepresentativeProvenance() throws {
        let library = try MoleculeLibrary(directory: content)
        let mixtures = [("ketamine", "esketamine"), ("methylphenidate", "dexmethylphenidate"),
                        ("amphetamine", "dextroamphetamine"), ("modafinil", "armodafinil")]
        for (mixtureID, representativeID) in mixtures {
            let mixture = try library.molecule(for: mixtureID)
            let representative = try library.molecule(for: representativeID)
            XCTAssertEqual(mixture.inchiKey.prefix(14), representative.inchiKey.prefix(14))
            XCTAssertNotEqual(mixture.inchiKey, representative.inchiKey)
            XCTAssertEqual(mixture.modelSourceURL, representative.modelSourceURL)
        }
        let arketamine = try library.molecule(for: "arketamine")
        let esketamine = try library.molecule(for: "esketamine")
        XCTAssertNotEqual(arketamine.inchiKey, esketamine.inchiKey)
        XCTAssertNotEqual(arketamine.sourceURL, esketamine.sourceURL)
        XCTAssertEqual(try library.molecule(for: "proxodolol").formula, "C17H25N3O4")
        // The first name match in PubChem identifies a different ICI diastereomer.
        XCTAssertEqual(try library.molecule(for: "ici-118551").inchiKey, "VFIDUCMKNJIJTO-XJKSGUPXSA-N")
    }

    func testExperimentalModelsRetainTheirDepositedGeometryAndProvenance() throws {
        let library = try MoleculeLibrary(directory: content)

        // DAMGO is a modified five-residue peptide chain in this cryo-EM entry.
        let damgo = try library.molecule(for: "damgo")
        XCTAssertEqual(damgo.modelSourceURL.absoluteString, "https://www.rcsb.org/structure/6DDE")
        XCTAssertTrue(damgo.modelDescription.contains("chain D"))
        XCTAssertEqual(damgo.inchiKey, "HPZJMUBDEAMBFI-WTNAPCKOSA-N")
        XCTAssertEqual(damgo.atoms.count, 37)
        XCTAssertEqual(damgo.bonds.count, 38)
        let terminalNitrogen = try XCTUnwrap(damgo.atoms.first)
        XCTAssertEqual(terminalNitrogen.element, "N")
        XCTAssertEqual(terminalNitrogen.x, 118.317, accuracy: 0.0001)

        let arketamine = try library.molecule(for: "arketamine")
        let esketamine = try library.molecule(for: "esketamine")
        XCTAssertEqual(arketamine.modelSourceURL.lastPathComponent, "4F8H")
        XCTAssertEqual(esketamine.modelSourceURL.lastPathComponent, "7EU7")

        // The PDB instance selected for the unspecified atenolol entry is R.
        // Showing this deposit for the separately listed S isomer would invert its center.
        let atenolol = try library.molecule(for: "atenolol")
        let sAtenolol = try library.molecule(for: "s-atenolol")
        XCTAssertEqual(atenolol.modelSourceURL.lastPathComponent, "2OTF")
        XCTAssertEqual(sAtenolol.modelSourceURL.host, "pubchem.ncbi.nlm.nih.gov")
        XCTAssertTrue(sAtenolol.modelDescription.contains("Computed"))
    }

    func testSaltRetainsItsCounterionAndGasUsesMeasuredGeometry() throws {
        let library = try MoleculeLibrary(directory: content)
        let salt = try library.molecule(for: "sodium-oxybate")
        let sodium = try XCTUnwrap(salt.atoms.firstIndex { $0.element == "Na" })
        XCTAssertEqual(salt.atoms[sodium].charge, 1)
        XCTAssertEqual(salt.atoms.reduce(0) { $0 + $1.charge }, 0)
        XCTAssertFalse(salt.bonds.contains { $0.start == sodium || $0.end == sodium })
        let gas = try library.molecule(for: "nitrous-oxide")
        XCTAssertEqual(gas.atoms.map(\.element), ["N", "N", "O"])
        XCTAssertEqual(abs(gas.atoms[0].x - gas.atoms[1].x), 1.1282, accuracy: 0.0001)
        XCTAssertEqual(abs(gas.atoms[2].x - gas.atoms[1].x), 1.1842, accuracy: 0.0001)
        XCTAssertEqual(gas.modelSourceURL.host, "cccbdb.nist.gov")
    }

    func testInvalidModelFailsAtInspectionAndReleaseValidation() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let models = root.appendingPathComponent("Molecules/Models")
        try FileManager.default.createDirectory(at: models, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("{}".utf8).write(to: models.appendingPathComponent("damgo.json"))
        let library = try MoleculeLibrary(directory: root)
        XCTAssertThrowsError(try library.molecule(for: "damgo"))
        XCTAssertThrowsError(try library.molecule(for: "unlisted"))
        XCTAssertThrowsError(try library.validate(drugIDs: ["damgo"]))
        XCTAssertThrowsError(try library.validate(drugIDs: ["damgo", "missing"]))

        // A syntactically valid record with a bad bond must fail before indexing atoms.
        let original = try Data(contentsOf: content.appendingPathComponent("Molecules/Models/damgo.json"))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
        object["bonds"] = [["start": 3, "end": 9999, "order": 1]]
        try JSONSerialization.data(withJSONObject: object).write(to: models.appendingPathComponent("damgo.json"))
        XCTAssertThrowsError(try library.molecule(for: "damgo")) { error in
            XCTAssertTrue(error.localizedDescription.contains("Invalid bond in damgo"))
        }
    }
}
