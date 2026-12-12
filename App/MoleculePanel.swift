import AtlasCore
import ImageIO
import SwiftUI

/// Decode only the selected structure, away from the main actor. The resulting
/// image and geometry live with the open study, never in persisted history.
struct MoleculePlate {
    let molecule: Molecule
    let depiction: CGImage?

    static func load(_ drugID: String, from library: MoleculeLibrary) async -> Result<Self, Error> {
        await Task.detached(priority: .userInitiated) {
            Result {
                let molecule = try library.molecule(for: drugID)
                let source = CGImageSourceCreateWithURL(molecule.depictionURL as CFURL, nil)
                let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
                let image = source.flatMap { CGImageSourceCreateImageAtIndex($0, 0, options) }
                return Self(molecule: molecule, depiction: image)
            }
        }.value
    }
}

struct MoleculePanel: View {
    let record: Result<MoleculePlate, Error>?
    @Binding var state: MoleculeState

    var body: some View {
        switch record {
        case .success(let plate):
            if state.inspecting {
                MoleculeInspector(molecule: plate.molecule, depiction: plate.depiction, state: $state)
            } else {
                preview(plate.molecule, depiction: plate.depiction)
            }
        case .failure:
            ContentUnavailableView("Structure unavailable", systemImage: "hexagon",
                                   description: Text("This substance’s structure could not be read from the bundled edition."))
        case nil:
            ProgressView("Loading structure")
        }
    }

    private func preview(_ molecule: Molecule, depiction: CGImage?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Molecular structure").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(molecule.formula).font(.subheadline.monospaced()).foregroundStyle(Color.atlasMuted)
                    .accessibilityLabel("Molecular formula, " + molecule.formula)
            }
            Button { state.inspecting = true } label: {
                VStack(spacing: 0) {
                    if let depiction {
                        // The source image uses dark chemical bonds and a light canvas in both appearances.
                        Image(decorative: depiction, scale: 1).resizable().scaledToFit()
                            .padding(12).frame(maxWidth: .infinity).frame(height: 175)
                            .background(.white)
                    } else {
                        Text("2D depiction unavailable").font(.subheadline)
                            .frame(maxWidth: .infinity).frame(minHeight: 88)
                    }
                    HStack {
                        Label("Explore 2D and 3D", systemImage: "cube.transparent")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .foregroundStyle(.white).padding(12).background(Color.atlasCover)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Inspect the 2D and 3D structure of " + molecule.name)
            .accessibilityIdentifier("inspect-molecule-" + molecule.drugID)
            if !molecule.chemicalForm.isEmpty {
                Text(molecule.chemicalForm).font(.footnote).foregroundStyle(Color.atlasMuted)
            }
        }
    }
}
