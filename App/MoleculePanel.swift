import AtlasCore
import ImageIO
import SwiftUI

/// Keeps the expensive scene out of the study page until the reader opens a structure.
struct MoleculePanel: View {
    let drugID: String
    let library: MoleculeLibrary

    var body: some View {
        MoleculePlate(drugID: drugID, library: library)
            .id(drugID)
    }
}

private struct MoleculePlate: View {
    let drugID: String
    let library: MoleculeLibrary
    @State private var record: Result<Molecule, Error>?
    @State private var depiction: CGImage?

    var body: some View {
        Group {
            if let record {
                switch record {
                case .success(let molecule):
                    plate(molecule)
                case .failure:
                    ContentUnavailableView("Structure unavailable", systemImage: "hexagon",
                                           description: Text("This substance’s structure could not be read from the bundled edition."))
                }
            } else {
                ProgressView("Loading structure")
            }
        }
        .task {
            let result = Result { try library.molecule(for: drugID) }
            if case .success(let molecule) = result,
               let source = CGImageSourceCreateWithURL(molecule.depictionURL as CFURL, nil) {
                depiction = CGImageSourceCreateImageAtIndex(source, 0, nil)
            }
            record = result
        }
    }

    private func plate(_ molecule: Molecule) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Molecular structure").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(molecule.formula).font(.subheadline.monospaced()).foregroundStyle(Color.atlasMuted)
                    .accessibilityLabel("Molecular formula, " + molecule.formula)
            }
            NavigationLink {
                MoleculeInspector(molecule: molecule, depiction: depiction)
            } label: {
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
            .accessibilityIdentifier("inspect-molecule-" + drugID)
            if !molecule.chemicalForm.isEmpty {
                Text(molecule.chemicalForm).font(.footnote).foregroundStyle(Color.atlasMuted)
            }
        }
    }
}
