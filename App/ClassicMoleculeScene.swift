#if os(iOS)
import AtlasCore
import SceneKit
import SwiftUI

/// Older mobile systems can crash while RealityKit is rendering the non-AR
/// viewport. Use a static, on-demand SceneKit view for this range of OS versions.
/// Selection and camera state remain in the inspector across renderer changes.
@available(iOS, introduced: 17, obsoleted: 26)
struct ClassicMoleculeScene: UIViewRepresentable {
    let model: MoleculeScene

    func makeCoordinator() -> Coordinator { Coordinator(model) }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        context.coordinator.install(view)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.update(model)
    }

    @MainActor
    final class Coordinator: NSObject {
        private var model: MoleculeScene
        private let pivot = SCNNode()
        private var fit: Float = 1
        private var atoms = [SCNNode]()
        private var bonds = [[SCNNode]]()
        private var lastAtom: Int?
        private var lastFeature: Int?

        init(_ model: MoleculeScene) { self.model = model }

        func install(_ view: SCNView) {
            let scene = SCNScene()
            scene.background.contents = MoleculePalette.color(rgb: 0x0E181D)
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 40
            camera.camera?.projectionDirection = .vertical
            camera.camera?.zNear = 0.05
            camera.simdPosition = [0, 0, 4.5]
            scene.rootNode.addChildNode(camera)
            scene.rootNode.addChildNode(pivot)
            for (position, intensity) in [(SIMD3<Float>(3, 5, 4), CGFloat(1100)),
                                          (SIMD3<Float>(-3, 0, -2), CGFloat(650))] {
                let light = SCNNode()
                light.light = SCNLight()
                light.light?.type = .directional
                light.light?.intensity = intensity
                light.simdPosition = position
                light.simdLook(at: .zero)
                scene.rootNode.addChildNode(light)
            }
            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.intensity = 320
            scene.rootNode.addChildNode(ambient)

            let geometry = MoleculeGeometry(model.molecule)
            fit = geometry.fit
            atoms = geometry.points.enumerated().map { index, point in
                let symbol = model.molecule.atoms[index].element
                let sphere = SCNSphere(radius: CGFloat(MoleculePalette.radius(symbol)))
                sphere.firstMaterial?.diffuse.contents = MoleculePalette.color(symbol)
                let node = SCNNode(geometry: sphere)
                node.name = String(index)
                node.simdPosition = point
                pivot.addChildNode(node)
                return node
            }
            bonds = geometry.bonds.map { lanes in
                lanes.map { lane in
                    let rod = SCNCylinder(radius: 1, height: 1)
                    rod.radialSegmentCount = 16
                    rod.firstMaterial?.diffuse.contents = MoleculePalette.color(rgb: 0xA2B4B8)
                    let node = SCNNode(geometry: rod)
                    node.simdOrientation = lane.orientation
                    node.simdScale = lane.scale
                    node.simdPosition = lane.position
                    pivot.addChildNode(node)
                    return node
                }
            }
            view.scene = scene
            view.pointOfView = camera
            view.antialiasingMode = .multisampling4X
            let pan = UIPanGestureRecognizer(target: self, action: #selector(dragged))
            pan.maximumNumberOfTouches = 1
            let tap = UITapGestureRecognizer(target: self, action: #selector(picked))
            tap.require(toFail: pan)
            view.addGestureRecognizer(pan)
            view.addGestureRecognizer(tap)
            view.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(magnified)))
        }

        func update(_ next: MoleculeScene) {
            model = next
            pivot.simdOrientation = next.camera.orientation
            pivot.simdScale = SIMD3(repeating: next.camera.scale(fit: fit, aspectRatio: next.aspectRatio))
            guard lastAtom != next.selectedAtom || lastFeature != next.feature?.id else { return }
            let members = Set(next.feature?.atoms ?? [])
            let edges = Set(next.feature?.bonds ?? [])
            let teal = MoleculePalette.color(rgb: 0x45E5C1)
            for (index, node) in atoms.enumerated() {
                let selected = index == next.selectedAtom
                let color = members.contains(index) ? teal : MoleculePalette.color(next.molecule.atoms[index].element)
                node.simdScale = SIMD3(repeating: selected ? 1.22 : 1)
                node.geometry?.firstMaterial?.diffuse.contents = selected ? MoleculePalette.color(rgb: 0xFFD36B) : color
            }
            for (index, lanes) in bonds.enumerated() {
                let color = edges.contains(index) ? teal : MoleculePalette.color(rgb: 0xA2B4B8)
                for lane in lanes { lane.geometry?.firstMaterial?.diffuse.contents = color }
            }
            lastAtom = next.selectedAtom
            lastFeature = next.feature?.id
        }

        @objc private func picked(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? SCNView else { return }
            let hits = view.hitTest(gesture.location(in: view), options: nil)
            // Only spheres carry an atom index. A cylinder may overlap a sphere.
            if let index = hits.lazy.compactMap({ $0.node.name.flatMap(Int.init) }).first,
               atoms.indices.contains(index) {
                model.selectedAtom = index
            }
        }

        @objc private func dragged(_ gesture: UIPanGestureRecognizer) {
            guard gesture.state == .changed else { return }
            let delta = gesture.translation(in: gesture.view)
            gesture.setTranslation(.zero, in: gesture.view)
            model.camera.rotate(dx: Float(delta.x) * 0.011, dy: Float(delta.y) * 0.011)
        }

        @objc private func magnified(_ gesture: UIPinchGestureRecognizer) {
            guard gesture.state == .changed else { return }
            model.camera.magnify(by: Float(gesture.scale))
            gesture.scale = 1
        }
    }
}
#endif
