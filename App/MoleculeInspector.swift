import AtlasCore
import SwiftUI

/// A destination in the study stack. Keep camera poses and selection above
/// both renderers so changing dimensions or closing the panel loses no work.
struct MoleculeInspector: View {
    let molecule: Molecule
    let depiction: CGImage?
    @Binding var state: MoleculeState

    // Resolve the saved graph membership in this validated structure only.
    // Keeping a MolecularFeature in the snapshot would copy scientific records.
    private var feature: MolecularFeature? {
        guard let occurrence = state.occurrenceID else { return nil }
        return molecule.features.first { $0.occurrenceID == occurrence }
    }

    private var selectedFeature: Binding<MolecularFeature?> {
        Binding(get: { feature }, set: { state.occurrenceID = $0?.occurrenceID })
    }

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
                    if state.showingPanel {
                        Divider()
                        MoleculeAtomPanel(molecule: molecule, selectedAtom: selection, feature: selectedFeature)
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
        #endif
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button { state.inspecting = false } label: { Label("Back", systemImage: "chevron.left") }
                    .keyboardShortcut("[", modifiers: .command)
                    .accessibilityIdentifier("molecule-back")
            }
        }
    }

    private var selection: Binding<Int?> {
        Binding(get: { state.selectedAtom }, set: { index in
            state.selectedAtom = index
            state.showingPanel = true
            guard let index else {
                state.occurrenceID = nil
                return
            }
            if feature?.atoms.contains(index) == true { return }
            let matches = molecule.features(at: index)
            state.occurrenceID = (matches.first { $0.relevance != nil } ?? matches.first)?.occurrenceID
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
            Button { state.showingPanel.toggle() } label: {
                Image(systemName: "sidebar.right").font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut("i", modifiers: .command)
            .accessibilityLabel(state.showingPanel ? "Hide atom inspection" : "Show atom inspection")
            .accessibilityIdentifier("molecule-inspector-toggle")
            .help(state.showingPanel ? "Hide atom inspection" : "Show atom inspection")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
    }

    private func mode(_ title: String, isSpatial: Bool) -> some View {
        let active = state.spatial == isSpatial
        return Button { state.spatial = isSpatial } label: {
            Text(title).font(.subheadline.weight(.semibold))
                .frame(minWidth: 55, minHeight: 44)
                .foregroundStyle(active ? .white : Color.atlasInk)
                .background(active ? Color.atlasCover : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityValue(active ? "Selected" : "")
        .accessibilityIdentifier("molecule-" + title.lowercased())
    }

    private var stage: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                if !state.spatial, let depiction {
                    MoleculeDiagram(molecule: molecule, image: depiction, feature: feature,
                                    camera: $state.diagram, selectedAtom: selection)
                } else {
                    let model = MoleculeScene(molecule: molecule, feature: feature,
                                              aspectRatio: proxy.size.width / max(proxy.size.height, 1),
                                              camera: $state.camera, selectedAtom: selection)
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
                if state.spatial {
                    control("Rotate left", symbol: "arrow.left", key: .leftArrow) { state.camera.rotate(dx: -0.3, dy: 0) }
                        .accessibilityValue(degrees(state.camera.yaw))
                    control("Rotate right", symbol: "arrow.right", key: .rightArrow) { state.camera.rotate(dx: 0.3, dy: 0) }
                        .accessibilityValue(degrees(state.camera.yaw))
                    control("Rotate up", symbol: "arrow.up", key: .upArrow) { state.camera.rotate(dx: 0, dy: -0.3) }
                        .accessibilityValue(degrees(state.camera.pitch))
                    control("Rotate down", symbol: "arrow.down", key: .downArrow) { state.camera.rotate(dx: 0, dy: 0.3) }
                        .accessibilityValue(degrees(state.camera.pitch))
                    Divider().frame(height: 22).overlay(.white.opacity(0.35))
                }
                control("Zoom out", symbol: "minus.magnifyingglass", key: "-") { zoom(1 / 1.3) }
                    .accessibilityValue(scale)
                control("Zoom in", symbol: "plus.magnifyingglass", key: "+") { zoom(1.3) }
                    .accessibilityValue(scale)
                control("Reset view", symbol: "arrow.counterclockwise", key: "0") {
                    if state.spatial { state.camera = MoleculeCamera() } else { state.diagram = DiagramCamera() }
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
        let zoom = state.spatial ? Double(state.camera.zoom) : Double(state.diagram.zoom)
        return zoom.formatted(.percent.precision(.fractionLength(0)))
    }

    private func zoom(_ factor: CGFloat) {
        if state.spatial { state.camera.magnify(by: Float(factor)) } else { state.diagram.magnify(by: factor) }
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
