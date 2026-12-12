import AtlasCore
import SwiftUI

/// Pan is a fraction of the full image, so resizing the window keeps the same
/// part of the diagram in view. Both gestures and buttons use the same limits.
struct DiagramCamera {
    private(set) var zoom: CGFloat = 1
    private(set) var offset: CGSize = .zero

    mutating func magnify(by factor: CGFloat) {
        guard factor.isFinite, factor > 0 else { return }
        zoom = min(6, max(1, zoom * factor))
        if zoom == 1 { offset = .zero }
    }

    mutating func pan(by delta: CGSize, in image: CGSize, viewport: CGSize) {
        let limit = CGSize(width: max(0, image.width - viewport.width) / 2,
                           height: max(0, image.height - viewport.height) / 2)
        func shift(_ offset: CGFloat, _ delta: CGFloat, _ size: CGFloat, _ limit: CGFloat) -> CGFloat {
            size > 0 ? min(limit, max(-limit, offset * size + delta)) / size : 0
        }
        offset.width = shift(offset.width, delta.width, image.width, limit.width)
        offset.height = shift(offset.height, delta.height, image.height, limit.height)
    }
}

/// Use the original drawing with its labels and stereochemistry. One transform
/// positions the drawing, substructure overlay and nearest-atom hit targets.
struct MoleculeDiagram: View {
    let molecule: Molecule
    let image: CGImage
    let feature: MolecularFeature?
    @Binding var camera: DiagramCamera
    @Binding var selectedAtom: Int?
    @GestureState private var magnification: CGFloat = 1
    @GestureState private var translation: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            let viewport = geometry.size
            let rect = drawingRect(in: viewport)
            let points = molecule.positions.map {
                CGPoint(x: rect.minX + CGFloat($0.x) * rect.width, y: rect.minY + CGFloat($0.y) * rect.height)
            }
            Canvas { context, _ in
                context.draw(Image(decorative: image, scale: 1), in: rect)
                annotate(&context, points: points, width: rect.width)
            }
            .background(.white)
            .clipped()
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                let distances = points.map { hypot(tap.location.x - $0.x, tap.location.y - $0.y) }
                if let index = distances.indices.min(by: { distances[$0] < distances[$1] }),
                   distances[index] <= 24 {
                    selectedAtom = index
                }
            })
            .simultaneousGesture(DragGesture()
                .updating($translation) { drag, state, _ in state = drag.translation }
                .onEnded { camera.pan(by: $0.translation, in: rect.size, viewport: viewport) })
            .simultaneousGesture(MagnifyGesture()
                .updating($magnification) { pinch, state, _ in state = pinch.magnification }
                .onEnded { camera.magnify(by: $0.magnification) })
        }
    }

    private func drawingRect(in viewport: CGSize) -> CGRect {
        var preview = camera
        preview.magnify(by: magnification)
        let factor = min(viewport.width / CGFloat(image.width), viewport.height / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * factor * preview.zoom,
                          height: CGFloat(image.height) * factor * preview.zoom)
        preview.pan(by: translation, in: size, viewport: viewport)
        return CGRect(x: (viewport.width - size.width) / 2 + preview.offset.width * size.width,
                      y: (viewport.height - size.height) / 2 + preview.offset.height * size.height,
                      width: size.width, height: size.height)
    }

    private func annotate(_ context: inout GraphicsContext, points: [CGPoint], width: CGFloat) {
        let radius = min(22, max(7, width * 0.02))
        func halo(_ index: Int) -> Path {
            let point = points[index]
            return Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                                          width: 2 * radius, height: 2 * radius))
        }
        if let feature {
            // Highlight only edges in this match. A neighboring ring may share
            // atoms without sharing every bond.
            var path = Path()
            for edge in feature.bonds {
                let bond = molecule.bonds[edge]
                path.move(to: points[bond.start])
                path.addLine(to: points[bond.end])
            }
            let tint = Color(red: 0, green: 0.79, blue: 0.64)
            context.blendMode = .multiply
            context.stroke(path, with: .color(tint.opacity(0.35)),
                           style: StrokeStyle(lineWidth: radius * 1.5, lineCap: .round))
            for index in feature.atoms {
                context.fill(halo(index), with: .color(tint.opacity(0.45)))
            }
            context.blendMode = .normal
        }
        if let selectedAtom {
            let path = halo(selectedAtom)
            context.stroke(path, with: .color(.black.opacity(0.8)), lineWidth: 4)
            context.stroke(path, with: .color(.yellow), lineWidth: 2.5)
        }
    }
}
