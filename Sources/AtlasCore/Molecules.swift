import Foundation
import ImageIO

/// Heavy-atom coordinates in ångströms. Charge is the atom’s formal charge in the
/// displayed structure. Hydrogens are implicit in the 3D view and included in the formula.
public struct MoleculeAtom: Decodable {
    public let element: String
    public let charge: Int
    public let x, y, z: Double
}

/// Zero-based endpoints refer to indices in the same molecule’s atom array.
/// Aromatic rings use a valid Kekulé assignment so every displayed order is integral.
public struct MoleculeBond: Decodable {
    public let start, end, order: Int
}

/// The 2D image depicts the catalog identity; the 3D model can illustrate one
/// stereoisomer of a mixture. The form and model descriptions document that distinction.
public struct Molecule: Decodable {
    public let drugID, name, formula, inchiKey: String
    public let chemicalForm, modelDescription: String
    public let sourceURL, modelSourceURL: URL
    public let atoms: [MoleculeAtom]
    public let bonds: [MoleculeBond]
    public fileprivate(set) var positions = [MoleculePosition]()
    public fileprivate(set) var features = [MolecularFeature]()
    /// Digest of the validated model, including the chemical identity and atom order.
    public fileprivate(set) var fingerprint = ""
    public fileprivate(set) var depictionURL = URL(fileURLWithPath: "/")

    private enum CodingKeys: String, CodingKey {
        case drugID, name, formula, inchiKey, chemicalForm, modelDescription, sourceURL, modelSourceURL, atoms, bonds
    }
}

public struct MoleculeLibrary {
    private let folder: URL
    private let files: [String: URL]
    private let glossary: [String: FeatureDefinition]

    /// Index only file names at launch. Inspecting a compound loads its own atom and
    /// bond geometry, while the release validator exercises every bundled model.
    public init(directory: URL) throws {
        folder = directory.appendingPathComponent("Molecules", isDirectory: true)
        let models = folder.appendingPathComponent("Models", isDirectory: true)
        // Geometry is optional for reading the rest of the atlas. A missing
        // folder still fails the roster comparison in validate(drugIDs:).
        let resources = FileManager.default.fileExists(atPath: models.path)
            ? try FileManager.default.contentsOfDirectory(
                at: models, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
            : []
        var indexed = [String: URL]()
        for file in resources where file.pathExtension == "json" {
            let id = file.deletingPathExtension().lastPathComponent
            guard !id.isEmpty, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }),
                  indexed[id] == nil else {
                throw AtlasError("Invalid or duplicate molecule ID: \(id)")
            }
            indexed[id] = file
        }
        files = indexed
        // Leave malformed or missing assets to inspection and publication checks.
        // A glossary problem must not prevent students from opening the body maps.
        glossary = (try? JSONDecoder().decode([String: FeatureDefinition].self,
            from: Data(contentsOf: folder.appendingPathComponent("Glossary.json")))) ?? [:]
    }

    /// Read only annotation metadata on the index builder's background task.
    /// The resolver validates the pinned model, depiction and full annotation
    /// against one another before opening any occurrence.
    struct FeatureIndex: Decodable {
        let drugID, inchiKey, modelSHA256: String
        let groups: [MoleculeAnnotations.Match]
        let notes: [MolecularRelevance]
    }

    func searchFeatures(for drugID: String, identity: String) -> FeatureIndex? {
        guard files[drugID] != nil, !glossary.isEmpty else { return nil }
        let file = folder.appendingPathComponent("Annotations/\(drugID).json")
        guard let data = try? Data(contentsOf: file),
              let index = try? JSONDecoder().decode(FeatureIndex.self, from: data),
              index.drugID == drugID, index.inchiKey == identity, index.modelSHA256.count == 64,
              Set(index.groups).count == index.groups.count,
              index.groups.allSatisfy({ glossary[$0.key] != nil && !$0.atoms.isEmpty &&
                  $0.atoms.allSatisfy { (0..<Int.max).contains($0) } })
        else { return nil }
        return index
    }

    func definition(for key: String) -> FeatureDefinition? { glossary[key] }

    public func molecule(for drugID: String) throws -> Molecule {
        guard let file = files[drugID] else { throw AtlasError("Missing molecular structure for \(drugID).") }
        let data = try Data(contentsOf: file)
        var row = try JSONDecoder().decode(Molecule.self, from: data)
        guard row.drugID == drugID else { throw AtlasError("Mismatched structure in \(file.lastPathComponent).") }
        row.depictionURL = folder.appendingPathComponent("Depictions", isDirectory: true)
            .appendingPathComponent(drugID + ".png")
        try validateRecord(row)
        let annotations = folder.appendingPathComponent("Annotations", isDirectory: true)
            .appendingPathComponent(drugID + ".json")
        let study = try JSONDecoder().decode(MoleculeAnnotations.self, from: Data(contentsOf: annotations))
        row.features = try study.validatedFeatures(for: row, modelData: data, glossary: glossary)
        row.fingerprint = study.modelSHA256
        row.positions = study.positions
        return row
    }

    /// Validate before giving the renderer any indices. A corrupt asset fails only the
    /// selected drug's inspection and reports its ID to the complete-edition audit.
    private func validateRecord(_ row: Molecule) throws {
        // Some research compounds have only a published structural diagram.
        // The source link identifies the actual identity record used for each model.
        let authorities = ["pubchem.ncbi.nlm.nih.gov", "pubmed.ncbi.nlm.nih.gov", "pmc.ncbi.nlm.nih.gov",
                           "www.guidetopharmacology.org", "drugcentral.org", "www.ebi.ac.uk"]
        let isXenon = row.formula == "Xe" && row.atoms.count == 1 && row.atoms.first?.element == "Xe"
            && row.atoms.first?.charge == 0 && row.bonds.isEmpty
        guard [row.name, row.formula, row.chemicalForm, row.modelDescription].allSatisfy({ !$0.isEmpty }),
              row.sourceURL.scheme == "https", let host = row.sourceURL.host, authorities.contains(host),
              row.modelSourceURL.scheme == "https", row.modelSourceURL.host != nil,
              row.inchiKey.range(of: #"^[A-Z]{14}-[A-Z]{10}-[A-Z]$"#, options: .regularExpression) != nil,
              isXenon || (row.atoms.count >= 2 && !row.bonds.isEmpty),
              row.atoms.allSatisfy({ !$0.element.isEmpty && $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else {
            throw AtlasError("Invalid molecular metadata or coordinates for \(row.drugID).")
        }
        var seen = Set<[Int]>()
        for bond in row.bonds {
            guard row.atoms.indices.contains(bond.start), row.atoms.indices.contains(bond.end),
                  bond.start != bond.end, (1...3).contains(bond.order),
                  seen.insert([min(bond.start, bond.end), max(bond.start, bond.end)]).inserted else {
                throw AtlasError("Invalid bond in \(row.drugID).")
            }
            let a = row.atoms[bond.start], b = row.atoms[bond.end]
            let dx = a.x - b.x, dy = a.y - b.y, dz = a.z - b.z
            guard (0.49...9).contains(dx * dx + dy * dy + dz * dz) else {
                throw AtlasError("Implausible bonded distance in \(row.drugID).")
            }
        }
    }

    /// Publication validates the complete catalog. Geometry also permits genuinely linear
    /// compounds such as nitrous oxide, which can have two constant coordinate axes.
    public func validate(drugIDs: Set<String>) throws {
        let differences = drugIDs.symmetricDifference(files.keys)
        guard differences.isEmpty else {
            throw AtlasError("Molecular coverage differs from the drug roster: \(differences.sorted().joined(separator: ", ")).")
        }
        for (subdirectory, suffix) in [("Annotations", "json"), ("Depictions", "png")] {
            let resources = try FileManager.default.contentsOfDirectory(
                at: folder.appendingPathComponent(subdirectory), includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles])
            let identifiers = resources.filter { $0.pathExtension == suffix }
                .map { $0.deletingPathExtension().lastPathComponent }
            guard Set(identifiers) == drugIDs else {
                throw AtlasError("The molecular \(subdirectory) directory differs from the drug roster.")
            }
        }
        for drugID in files.keys.sorted() {
            let row = try molecule(for: drugID)
            // A valid signature can precede truncated pixel data. Force a complete
            // decode at publication time so a broken structure cannot ship.
            let decode = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(row.depictionURL as CFURL, nil),
                  CGImageSourceGetType(source) as String? == "public.png",
                  let image = CGImageSourceCreateImageAtIndex(source, 0, decode),
                  image.width > 0, image.height > 0,
                  CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else {
                throw AtlasError("Invalid molecular depiction for \(row.drugID).")
            }
        }
    }
}
