import AtlasCore
import RealityKit
import SwiftUI

#if os(macOS)
import AppKit
typealias SceneColor = NSColor
typealias MoleculeRepresentable = NSViewRepresentable
private typealias OrbitGesture = NSPanGestureRecognizer
private typealias ZoomGesture = NSMagnificationGestureRecognizer
private typealias SelectGesture = NSClickGestureRecognizer
#else
import UIKit
typealias SceneColor = UIColor
typealias MoleculeRepresentable = UIViewRepresentable
private typealias OrbitGesture = UIPanGestureRecognizer
private typealias ZoomGesture = UIPinchGestureRecognizer
private typealias SelectGesture = UITapGestureRecognizer
#endif

/// The camera has no inertia or automatic motion. Discrete controls and gestures edit the same pose.
struct MoleculeCamera {
    private(set) var yaw: Float = -0.23
    private(set) var pitch: Float = 0.15
    private(set) var zoom: Float = 1

    var orientation: simd_quatf {
        simd_quatf(angle: pitch, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0])
    }

    func scale(fit: Float, aspectRatio: CGFloat) -> Float {
        // The camera has a fixed vertical field of view. The width limits
        // the visible model size when the viewport is tall and narrow.
        fit * Float(min(1, max(aspectRatio, 0.01))) * zoom
    }

    mutating func rotate(dx: Float, dy: Float) {
        yaw = (yaw + dx).truncatingRemainder(dividingBy: 2 * .pi)
        pitch = min(.pi / 2, max(-.pi / 2, pitch + dy))
    }

    mutating func magnify(by factor: Float) {
        guard factor.isFinite, factor > 0 else { return }
        zoom = min(2.8, max(0.45, zoom * factor))
    }
}

/// Element colors follow familiar ball-and-stick conventions. The textual inspector identifies
/// elements, atom numbers and bond orders independently of the palette.
enum MoleculePalette {
    static let stage = Color(red: 0.055, green: 0.095, blue: 0.115)

    private static let elements: [String: (String, UInt32)] = [
        "H": ("Hydrogen", 0xF4F5F4), "B": ("Boron", 0xEAB5AB), "C": ("Carbon", 0x869B9F),
        "N": ("Nitrogen", 0x6489F7), "O": ("Oxygen", 0xFE6860), "F": ("Fluorine", 0xB3E886),
        "Na": ("Sodium", 0xAD8CE8), "Mg": ("Magnesium", 0xA9E870), "Al": ("Aluminium", 0xD6B1A9),
        "Si": ("Silicon", 0xD1AD88), "P": ("Phosphorus", 0xFFAB5B), "S": ("Sulfur", 0xFBD767),
        "Cl": ("Chlorine", 0x79D986), "K": ("Potassium", 0xBD88F3), "Ca": ("Calcium", 0xA2CC7B),
        "Fe": ("Iron", 0xC88757), "Se": ("Selenium", 0xEE9774), "Br": ("Bromine", 0xBC7460),
        "I": ("Iodine", 0xB985DE), "Xe": ("Xenon", 0x51CDD6)
    ]

    static func name(_ symbol: String) -> String { elements[symbol]?.0 ?? symbol }

    static func color(_ symbol: String) -> SceneColor {
        color(rgb: elements[symbol]?.1 ?? 0xBDC9CB)
    }

    static func color(rgb: UInt32) -> SceneColor {
        SceneColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                   blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }

    /// A schematic ball-and-stick scale leaves the connections between atoms visible.
    static func radius(_ symbol: String) -> Float {
        switch symbol {
        case "H": 0.23
        case "C", "N", "O", "F": 0.37
        case "S", "P", "Cl": 0.43
        default: 0.46
        }
    }
}

/// Both rendering backends use the original atom order and exactly the same
/// coordinates. Multiple cylinders retain the index of their parent bond.
struct MoleculeGeometry {
    struct Rod {
        let position: SIMD3<Float>
        let orientation: simd_quatf
        let scale: SIMD3<Float>
    }

    let points: [SIMD3<Float>]
    let fit: Float
    let bonds: [[Rod]]

    init(_ molecule: Molecule) {
        let source = molecule.atoms.map { SIMD3<Float>(Float($0.x), Float($0.y), Float($0.z)) }
        let first = source.first ?? .zero
        let center = (source.reduce(first, simd_min) + source.reduce(first, simd_max)) / 2
        let centered = source.map { $0 - center }
        let bound = zip(centered, molecule.atoms).map { simd_length($0) + MoleculePalette.radius($1.element) }.max() ?? 1
        points = centered
        fit = 1.24 / max(bound, 0.1)
        bonds = molecule.bonds.map { edge in
            let start = centered[edge.start], end = centered[edge.end]
            let vector = end - start
            let length = simd_length(vector)
            guard length > 0.0001 else { return [] }
            let axis = vector / length
            let reference: SIMD3<Float> = abs(axis.z) < 0.85 ? [0, 0, 1] : [1, 0, 0]
            let perpendicular = simd_normalize(simd_cross(axis, reference))
            let count = min(3, max(1, edge.order))
            let width: Float = count == 1 ? 0.09 : 0.056
            return (0..<count).map { lane in
                let offset = (Float(lane) - Float(count - 1) / 2) * 0.16
                return Rod(position: (start + end) / 2 + offset * perpendicular,
                           orientation: simd_quatf(from: [0, 1, 0], to: axis),
                           scale: [width, length, width])
            }
        }
    }
}

/// The non-AR camera requires no camera permission or network connection.
struct MoleculeScene: MoleculeRepresentable {
    let molecule: Molecule
    let feature: MolecularFeature?
    let aspectRatio: CGFloat
    @Binding var camera: MoleculeCamera
    @Binding var selectedAtom: Int?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    #if os(macOS)
    func makeNSView(context: Context) -> ARView {
        let view = ARView(frame: .zero)
        context.coordinator.install(in: view)
        return view
    }

    func updateNSView(_ view: ARView, context: Context) { context.coordinator.update(self) }
    #else
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        context.coordinator.install(in: view)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) { context.coordinator.update(self) }
    #endif

    @MainActor
    final class Coordinator: NSObject {
        private var panel: MoleculeScene
        private weak var view: ARView?
        private let pivot = Entity()
        private var atoms = [ModelEntity]()
        private var bonds = [[ModelEntity]]()
        private var fitScale: Float = 1
        private var highlighted: Int?
        private var highlightedFeature: Int?
        private let groupMaterial = SimpleMaterial(color: MoleculePalette.color(rgb: 0x45E5C1),
                                                   roughness: 0.40, isMetallic: false)
        private let bondMaterial = SimpleMaterial(color: MoleculePalette.color(rgb: 0xA2B4B8),
                                                  roughness: 0.60, isMetallic: false)
        private let highlightMaterial = SimpleMaterial(color: MoleculePalette.color(rgb: 0xFFD36B),
                                                       roughness: 0.32, isMetallic: false)
        private var elementMaterials: [String: SimpleMaterial] = [:]

        init(_ panel: MoleculeScene) { self.panel = panel }

        func install(in view: ARView) {
            self.view = view
            view.environment.background = .color(MoleculePalette.color(rgb: 0x0E181D))
            let anchor = AnchorEntity(world: .zero)
            let camera = PerspectiveCamera()
            camera.camera.fieldOfViewInDegrees = 40
            camera.position = [0, 0, 4.5]
            anchor.addChild(camera)
            for (position, intensity) in [(SIMD3<Float>(3, 5, 4), Float(2300)),
                                          (SIMD3<Float>(-3, 0, -2), Float(950))] {
                let light = DirectionalLight()
                light.light.intensity = intensity
                light.look(at: .zero, from: position, relativeTo: nil)
                anchor.addChild(light)
            }
            anchor.addChild(pivot)
            view.scene.addAnchor(anchor)
            buildModel()

            let orbit = OrbitGesture(target: self, action: #selector(dragged(_:)))
            #if !os(macOS)
            orbit.maximumNumberOfTouches = 1
            #endif
            let select = SelectGesture(target: self, action: #selector(picked(_:)))
            #if os(iOS)
            select.require(toFail: orbit)
            #endif
            view.addGestureRecognizer(orbit)
            view.addGestureRecognizer(select)
            view.addGestureRecognizer(ZoomGesture(target: self, action: #selector(magnified(_:))))
            update(panel)
        }

        func update(_ newPanel: MoleculeScene) {
            panel = newPanel
            let pose = newPanel.camera
            pivot.orientation = pose.orientation
            pivot.scale = SIMD3(repeating: pose.scale(fit: fitScale, aspectRatio: newPanel.aspectRatio))

            let selection = panel.selectedAtom
            guard selection != highlighted || panel.feature?.id != highlightedFeature else { return }
            let members = Set(panel.feature?.atoms ?? [])
            let edges = Set(panel.feature?.bonds ?? [])
            for (index, entity) in atoms.enumerated() {
                let symbol = panel.molecule.atoms[index].element
                let base = members.contains(index) ? groupMaterial : material(for: symbol)
                let selected = index == selection
                entity.scale = SIMD3(repeating: MoleculePalette.radius(symbol) * (selected ? 1.22 : 1))
                entity.model?.materials = [selected ? highlightMaterial : base]
            }
            for (index, lanes) in bonds.enumerated() {
                let color = edges.contains(index) ? groupMaterial : bondMaterial
                for lane in lanes { lane.model?.materials = [color] }
            }
            highlighted = selection
            highlightedFeature = panel.feature?.id
        }

        private func material(for symbol: String) -> SimpleMaterial {
            if let material = elementMaterials[symbol] { return material }
            let material = SimpleMaterial(color: MoleculePalette.color(symbol), roughness: 0.50, isMetallic: false)
            elementMaterials[symbol] = material
            return material
        }

        private func buildModel() {
            let molecule = panel.molecule
            let geometry = MoleculeGeometry(molecule)
            fitScale = geometry.fit

            // All atoms instance the same mesh and collision shape. Only their transforms and materials vary.
            let sphere = MeshResource.generateSphere(radius: 1)
            let hitShape = ShapeResource.generateSphere(radius: 1.12)
            for (index, atom) in molecule.atoms.enumerated() {
                let entity = ModelEntity(mesh: sphere, materials: [material(for: atom.element)])
                entity.name = String(index)
                entity.position = geometry.points[index]
                entity.scale = SIMD3(repeating: MoleculePalette.radius(atom.element))
                entity.collision = CollisionComponent(shapes: [hitShape])
                pivot.addChild(entity)
                atoms.append(entity)
            }
            let rod = bondMesh()
            bonds = geometry.bonds.map { group in
                group.map { lane in
                    let entity = ModelEntity(mesh: rod, materials: [bondMaterial])
                    entity.position = lane.position
                    entity.orientation = lane.orientation
                    entity.scale = lane.scale
                    pivot.addChild(entity)
                    return entity
                }
            }
        }

        /// A shared unit cylinder works on iOS 17/macOS 14. Its open ends are inside the atom spheres.
        private func bondMesh() -> MeshResource {
            var positions: [SIMD3<Float>] = []
            var normals: [SIMD3<Float>] = []
            var indices: [UInt32] = []
            let segments = 16
            for i in 0..<segments {
                let angle = 2 * Float.pi * Float(i) / Float(segments)
                let radial = SIMD3<Float>(cos(angle), 0, sin(angle))
                positions += [radial + [0, -0.5, 0], radial + [0, 0.5, 0]]
                normals += [radial, radial]
                let a = UInt32(i * 2)
                let b = UInt32(((i + 1) % segments) * 2)
                indices += [a, a + 1, b, b, a + 1, b + 1]
            }
            var descriptor = MeshDescriptor(name: "Bond")
            descriptor.positions = MeshBuffers.Positions(positions)
            descriptor.normals = MeshBuffers.Normals(normals)
            descriptor.primitives = .triangles(indices)
            return (try? MeshResource.generate(from: [descriptor])) ?? .generateBox(size: [2, 1, 2])
        }

        @objc private func dragged(_ gesture: OrbitGesture) {
            guard let view, gesture.state == .changed else { return }
            let delta = gesture.translation(in: view)
            gesture.setTranslation(.zero, in: view)
            #if os(macOS)
            let dy = view.isFlipped ? delta.y : -delta.y
            #else
            let dy = delta.y
            #endif
            panel.camera.rotate(dx: Float(delta.x) * 0.011, dy: Float(dy) * 0.011)
        }

        @objc private func magnified(_ gesture: ZoomGesture) {
            guard gesture.state == .changed else { return }
            #if os(macOS)
            panel.camera.magnify(by: Float(1 + gesture.magnification))
            gesture.magnification = 0
            #else
            panel.camera.magnify(by: Float(gesture.scale))
            gesture.scale = 1
            #endif
        }

        @objc private func picked(_ gesture: SelectGesture) {
            guard let view, let atom = view.entity(at: gesture.location(in: view)),
                  let index = Int(atom.name), atoms.indices.contains(index) else { return }
            panel.selectedAtom = index
        }
    }
}
