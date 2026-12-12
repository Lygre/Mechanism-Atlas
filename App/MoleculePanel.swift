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
    @State private var inspecting = false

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
            Button { inspecting = true } label: {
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
                        Label("Inspect in 3D", systemImage: "cube.transparent")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .foregroundStyle(.white).padding(12).background(Color.atlasCover)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Inspect the 3D molecular structure of " + molecule.name)
            .accessibilityIdentifier("inspect-molecule-" + drugID)
            if !molecule.chemicalForm.isEmpty {
                Text(molecule.chemicalForm).font(.footnote).foregroundStyle(Color.atlasMuted)
            }
        }
        .sheet(isPresented: $inspecting) { MoleculeInspector(molecule: molecule) }
    }
}

/// An accessible atom menu and discrete camera buttons provide alternatives to spatial gestures.
private struct MoleculeInspector: View {
    let molecule: Molecule
    @Environment(\.dismiss) private var dismiss
    @State private var camera = MoleculeCamera()
    @State private var selectedAtom: Int?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("3D structure").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                        Spacer()
                        Text(molecule.formula).font(.subheadline.monospaced())
                    }
                    if !molecule.atoms.isEmpty {
                        MoleculeScene(molecule: molecule, camera: $camera, selectedAtom: $selectedAtom)
                            .aspectRatio(1.42, contentMode: .fit)
                            .frame(maxHeight: 335)
                            .frame(maxWidth: .infinity)
                            .background(MoleculePalette.stage)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .accessibilityHidden(true)
                        Text(molecule.atoms.count == 1
                             ? "Xenon is a single atom. Pinch to zoom or select the atom to inspect it."
                             : "Drag to rotate. Pinch to zoom. Select an atom to inspect its bonds.")
                            .font(.footnote).foregroundStyle(Color.atlasMuted)
                        cameraControls
                        Divider()
                        atomDetails
                    } else {
                        Text("This edition has no 3D coordinates for this structure.")
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("About this model").font(.headline).accessibilityAddTraits(.isHeader)
                        Text(molecule.modelDescription).font(.subheadline)
                        Link(destination: molecule.sourceURL) {
                            Label("Chemical structure source", systemImage: "arrow.up.right.square")
                        }.font(.subheadline.weight(.medium))
                        Link(destination: molecule.modelSourceURL) {
                            Label("3D model source", systemImage: "arrow.up.right.square")
                        }.font(.subheadline.weight(.medium))
                    }
                }
                .frame(maxWidth: 680, alignment: .leading).padding(18).frame(maxWidth: .infinity)
            }
            .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
            .navigationTitle(molecule.name)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("close-molecule")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 620, minHeight: 480, idealHeight: 760)
        #endif
    }

    private var cameraControls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { rotateButtons; Spacer(minLength: 4); zoomButtons }
            VStack(alignment: .leading, spacing: 6) { rotateButtons; zoomButtons }
        }
        .buttonStyle(.bordered)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Model orientation and zoom")
    }

    private var rotateButtons: some View {
        HStack(spacing: 4) {
            control("Rotate left", symbol: "arrow.left", key: .leftArrow) { camera.rotate(dx: -0.3, dy: 0) }
                .accessibilityValue(degrees(camera.yaw))
            control("Rotate right", symbol: "arrow.right", key: .rightArrow) { camera.rotate(dx: 0.3, dy: 0) }
                .accessibilityValue(degrees(camera.yaw))
            control("Rotate up", symbol: "arrow.up", key: .upArrow) { camera.rotate(dx: 0, dy: -0.3) }
                .accessibilityValue(degrees(camera.pitch))
            control("Rotate down", symbol: "arrow.down", key: .downArrow) { camera.rotate(dx: 0, dy: 0.3) }
                .accessibilityValue(degrees(camera.pitch))
        }
    }

    private var zoomButtons: some View {
        HStack(spacing: 4) {
            control("Zoom out", symbol: "minus.magnifyingglass", key: "-") { camera.magnify(by: 1 / 1.2) }
                .accessibilityValue(camera.zoom.formatted(.percent.precision(.fractionLength(0))))
            control("Zoom in", symbol: "plus.magnifyingglass", key: "+") { camera.magnify(by: 1.2) }
                .accessibilityValue(camera.zoom.formatted(.percent.precision(.fractionLength(0))))
            control("Reset view", symbol: "arrow.counterclockwise", key: "0") { camera = MoleculeCamera() }
        }
    }

    private func degrees(_ radians: Float) -> String { "\(Int((radians * 180 / .pi).rounded()))°" }

    private func control(_ title: String, symbol: String, key: KeyEquivalent,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(minWidth: 22, minHeight: 28) }
            .keyboardShortcut(key, modifiers: []).accessibilityLabel(title).help(title)
    }

    private var atomDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Atom inspection").font(.headline).accessibilityAddTraits(.isHeader)
            Picker("Selected atom", selection: $selectedAtom) {
                Text("Select an atom").tag(Int?.none)
                ForEach(molecule.atoms.indices, id: \.self) { index in
                    Text(atomName(index)).tag(Optional(index))
                }
            }
            .pickerStyle(.menu).accessibilityIdentifier("molecule-atom-picker")
            if let index = selectedAtom, molecule.atoms.indices.contains(index) {
                let atom = molecule.atoms[index]
                let adjacent = molecule.bonds.filter { $0.start == index || $0.end == index }
                Text("Formal charge " + charge(atom.charge)).font(.subheadline)
                if adjacent.isEmpty {
                    Text("No bonded neighbors in this model.").font(.subheadline)
                }
                ForEach(Array(adjacent.enumerated()), id: \.offset) { _, bond in
                    let neighbor = bond.start == index ? bond.end : bond.start
                    Button {
                        selectedAtom = neighbor
                    } label: {
                        Label(atomName(neighbor) + " · " + order(bond.order), systemImage: "arrow.turn.down.right")
                    }.font(.subheadline)
                }
            }
        }
    }

    private func atomName(_ index: Int) -> String {
        "\(MoleculePalette.name(molecule.atoms[index].element)) · atom \(index + 1)"
    }

    private func charge(_ value: Int) -> String { value > 0 ? "+\(value)" : String(value) }

    private func order(_ value: Int) -> String {
        switch value {
        case 1: "single bond"
        case 2: "double bond"
        case 3: "triple bond"
        default: "bond order \(value)"
        }
    }
}
