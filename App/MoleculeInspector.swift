import AtlasCore
import SwiftUI

/// A destination in the study stack. Keep camera poses and selection above
/// both renderers so changing dimensions or closing the panel loses no work.
struct MoleculeInspector: View {
    let molecule: Molecule
    let depiction: CGImage?
    @Environment(\.dismiss) private var back
    @State private var spatial = true
    @State private var camera = MoleculeCamera()
    @State private var diagram = DiagramCamera()
    @State private var selectedAtom: Int?
    @State private var feature: MolecularFeature?
    @State private var showingPanel = true

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            GeometryReader { proxy in
                let size = proxy.size
                let wide = size.width >= 750 || (size.height < 440 && size.width >= 580)
                let layout = wide
                    ? AnyLayout(HStackLayout(spacing: 0))
                    : AnyLayout(VStackLayout(spacing: 0))
                layout {
                    stage
                    if showingPanel {
                        Divider()
                        MoleculeAtomPanel(molecule: molecule, selectedAtom: selection, feature: $feature)
                            .frame(width: wide ? min(385, max(265, size.width * 0.4)) : nil,
                                   height: wide ? nil : size.height * 0.46)
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .background(Color.atlasPaper)
        .foregroundStyle(Color.atlasInk)
        .navigationTitle(molecule.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button { back() } label: { Label("Back", systemImage: "chevron.left") }
                    .keyboardShortcut("[", modifiers: .command)
                    .accessibilityIdentifier("molecule-back")
            }
        }
        #endif
    }

    private var selection: Binding<Int?> {
        Binding(get: { selectedAtom }, set: { index in
            selectedAtom = index
            showingPanel = true
            guard let index else {
                feature = nil
                return
            }
            if feature?.atoms.contains(index) == true { return }
            let matches = molecule.features(at: index)
            feature = matches.first { $0.relevance != nil } ?? matches.first
        })
    }

    private var controls: some View {
        HStack(spacing: 12) {
            HStack(spacing: 0) {
                mode("2D", isSpatial: false).disabled(depiction == nil)
                mode("3D", isSpatial: true)
            }
            .padding(3)
            .background(Color.atlasCard, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.atlasRule))
            Spacer(minLength: 0)
            ViewThatFits(in: .horizontal) {
                Text(molecule.formula).font(.subheadline.monospaced()).fixedSize()
                    .accessibilityLabel("Molecular formula, " + molecule.formula)
                EmptyView()
            }
            Spacer(minLength: 0)
            Button { showingPanel.toggle() } label: {
                Image(systemName: "sidebar.right").font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut("i", modifiers: .command)
            .accessibilityLabel(showingPanel ? "Hide atom inspection" : "Show atom inspection")
            .accessibilityIdentifier("molecule-inspector-toggle")
            .help(showingPanel ? "Hide atom inspection" : "Show atom inspection")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
    }

    private func mode(_ title: String, isSpatial: Bool) -> some View {
        let active = spatial == isSpatial
        return Button { spatial = isSpatial } label: {
            Text(title).font(.subheadline.weight(.semibold))
                .frame(minWidth: 55, minHeight: 36)
                .foregroundStyle(active ? .white : Color.atlasInk)
                .background(active ? Color.atlasCover : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("molecule-" + title.lowercased())
    }

    private var stage: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                if !spatial, let depiction {
                    MoleculeDiagram(molecule: molecule, image: depiction, feature: feature,
                                    camera: $diagram, selectedAtom: selection)
                } else {
                    let model = MoleculeScene(molecule: molecule, feature: feature,
                                              aspectRatio: proxy.size.width / max(proxy.size.height, 1),
                                              camera: $camera, selectedAtom: selection)
                    #if os(iOS)
                    if #available(iOS 26, *) {
                        model
                    } else {
                        ClassicMoleculeScene(model: model)
                    }
                    #else
                    model
                    #endif
                }
            }
            .clipped()
            .accessibilityHidden(true)
            HStack(spacing: 0) {
                if spatial {
                    control("Rotate left", symbol: "arrow.left", key: .leftArrow) { camera.rotate(dx: -0.3, dy: 0) }
                        .accessibilityValue(degrees(camera.yaw))
                    control("Rotate right", symbol: "arrow.right", key: .rightArrow) { camera.rotate(dx: 0.3, dy: 0) }
                        .accessibilityValue(degrees(camera.yaw))
                    control("Rotate up", symbol: "arrow.up", key: .upArrow) { camera.rotate(dx: 0, dy: -0.3) }
                        .accessibilityValue(degrees(camera.pitch))
                    control("Rotate down", symbol: "arrow.down", key: .downArrow) { camera.rotate(dx: 0, dy: 0.3) }
                        .accessibilityValue(degrees(camera.pitch))
                    Divider().frame(height: 22).overlay(.white.opacity(0.35))
                }
                control("Zoom out", symbol: "minus.magnifyingglass", key: "-") { zoom(1 / 1.3) }
                    .accessibilityValue(scale)
                control("Zoom in", symbol: "plus.magnifyingglass", key: "+") { zoom(1.3) }
                    .accessibilityValue(scale)
                control("Reset view", symbol: "arrow.counterclockwise", key: "0") {
                    if spatial { camera = MoleculeCamera() } else { diagram = DiagramCamera() }
                }
            }
            .foregroundStyle(.white)
            .padding(.vertical, 2)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Model orientation and zoom")
        }
        .background(MoleculePalette.stage)
    }

    private var scale: String {
        let zoom = spatial ? Double(camera.zoom) : Double(diagram.zoom)
        return zoom.formatted(.percent.precision(.fractionLength(0)))
    }

    private func zoom(_ factor: CGFloat) {
        if spatial { camera.magnify(by: Float(factor)) } else { diagram.magnify(by: factor) }
    }

    private func degrees(_ radians: Float) -> String { "\(Int((radians * 180 / .pi).rounded()))°" }

    private func control(_ title: String, symbol: String, key: KeyEquivalent,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(minWidth: 28, idealWidth: 44, maxWidth: 52, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(key, modifiers: [])
        .accessibilityLabel(title)
        .help(title)
    }
}
