import CryptoKit
import Foundation

/// The array is in **model order**, even when the source drawing numbers atoms
/// differently. Coordinates use the full uncropped PNG with a top-left origin.
public struct MoleculePosition: Decodable {
    public let drawingIndex: Int
    public let x, y: Double
    public let hydrogens: Int
    public let aromatic: Bool
}

public enum MolecularFeatureKind: String, Decodable, CaseIterable {
    case function, substituent, ring, system, scaffold, fragment

    public var title: String {
        switch self {
        case .function: "Functional group"
        case .substituent: "Substituent"
        case .ring: "Ring"
        case .system: "Ring system"
        case .scaffold: "Scaffold"
        case .fragment: "Chain fragment"
        }
    }
}

/// A note applies to one occurrence in one compound. An identical pattern in
/// another compound never inherits the note or its pharmacological interpretation.
public struct MolecularRelevance: Decodable {
    let group: Int
    public let text, title, locator: String
    public let url: URL
}

public struct MolecularFeature: Identifiable {
    public let id: Int
    public let key, title, explanation: String
    public let kind: MolecularFeatureKind
    public let atoms, bonds: [Int]
    public let relevance: MolecularRelevance?
}

extension Molecule {
    public func features(at index: Int) -> [MolecularFeature] {
        features.filter { $0.atoms.contains(index) }
    }
}

struct FeatureDefinition: Decodable {
    let kind: MolecularFeatureKind
    let title, explanation: String
}

struct MoleculeAnnotations: Decodable {
    struct Match: Decodable, Hashable {
        let key: String
        let atoms, bonds: [Int]

        /// Check exact bond membership rather than assuming every pair of selected
        /// atoms belongs to the same ring. Fused and bridged rings can share edges.
        func valid(in molecule: Molecule, kind: MolecularFeatureKind) -> Bool {
            guard let start = atoms.first, atoms == Set(atoms).sorted(), bonds == Set(bonds).sorted(),
                  atoms.allSatisfy(molecule.atoms.indices.contains),
                  bonds.allSatisfy(molecule.bonds.indices.contains) else { return false }
            var adjacency = [Int: [Int]]()
            for index in bonds {
                let bond = molecule.bonds[index]
                guard atoms.contains(bond.start), atoms.contains(bond.end) else { return false }
                adjacency[bond.start, default: []].append(bond.end)
                adjacency[bond.end, default: []].append(bond.start)
            }
            if kind == .ring {
                guard atoms.count >= 3, atoms.allSatisfy({ adjacency[$0]?.count == 2 }) else { return false }
            }
            if kind == .system && bonds.count <= atoms.count { return false }
            var reached = Set<Int>()
            var queue = [start]
            while let index = queue.popLast() {
                if reached.insert(index).inserted { queue.append(contentsOf: adjacency[index] ?? []) }
            }
            return reached.count == atoms.count
        }
    }

    let drugID, inchiKey, modelSHA256, imageSHA256: String
    let positions: [MoleculePosition]
    let groups: [Match]
    let notes: [MolecularRelevance]

    /// Both images and the ordered 3D graph are pinned. Checking only the chemical
    /// identity would miss an atom reorder or a drawing generated at a new scale.
    func validatedFeatures(for molecule: Molecule, modelData: Data,
                           glossary: [String: FeatureDefinition]) throws -> [MolecularFeature] {
        func digest(_ data: Data) -> String {
            SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        }
        let failure = AtlasError("Invalid atom mapping or substructure for \(molecule.drugID).")
        guard drugID == molecule.drugID, inchiKey == molecule.inchiKey,
              modelSHA256 == digest(modelData),
              imageSHA256 == digest(try Data(contentsOf: molecule.depictionURL)),
              positions.count == molecule.atoms.count,
              Set(positions.map(\.drawingIndex)) == Set(molecule.atoms.indices),
              positions.allSatisfy({ (0...1).contains($0.x) && (0...1).contains($0.y) && (0...4).contains($0.hydrogens) }),
              Set(groups).count == groups.count,
              Set(groups.flatMap(\.atoms)) == (molecule.formula == "Xe" ? [] : Set(molecule.atoms.indices)),
              Set(notes.map(\.group)).count == notes.count else { throw failure }
        for note in notes {
            guard groups.indices.contains(note.group), !note.title.isEmpty, !note.text.isEmpty, !note.locator.isEmpty,
                  note.url.scheme == "https", note.url.host != nil else { throw failure }
        }
        return try groups.enumerated().map { index, group in
            guard let definition = glossary[group.key],
                  !definition.title.isEmpty, !definition.explanation.isEmpty,
                  group.valid(in: molecule, kind: definition.kind) else { throw failure }
            return MolecularFeature(id: index, key: group.key, title: definition.title,
                                    explanation: definition.explanation, kind: definition.kind,
                                    atoms: group.atoms, bonds: group.bonds,
                                    relevance: notes.first { $0.group == index })
        }
    }
}
