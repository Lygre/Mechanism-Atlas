import AtlasCore
import SwiftUI

// Positions are diagram landmarks, not concentration measurements. Diffuse systems
// have an outside label; the artwork does not assign them to one anatomical site.
private struct Landmark {
    let region: BodyRegion
    let label: String
    let point: CGPoint?
    let right: Bool
    let row: Int

    init(_ region: BodyRegion, _ label: String, _ x: CGFloat?, _ y: CGFloat?, _ right: Bool, _ row: Int) {
        self.region = region
        self.label = label
        self.point = x.flatMap { x in y.map { CGPoint(x: x, y: $0) } }
        self.right = right
        self.row = row
    }

    static let all: [Landmark] = [
        .init(.brain, "Brain", 160, 32, false, 0), .init(.eye, "Eye", 169, 42, true, 0),
        .init(.ear, "Ear", 143, 46, false, 1), .init(.endocrine, "Endocrine", nil, nil, true, 1),
        .init(.lung, "Lung", 147, 105, false, 2), .init(.heart, "Heart", 169, 111, true, 2),
        .init(.liver, "Liver", 148, 139, false, 3), .init(.kidney, "Kidney", 179, 151, true, 3),
        .init(.gut, "Gut", 157, 167, false, 4), .init(.bladder, "Bladder", 160, 193, true, 4),
        .init(.vessels, "Vessels", nil, nil, false, 5), .init(.reproductive, "Reproductive", nil, nil, true, 5),
        .init(.muscle, "Muscle", nil, nil, false, 6), .init(.peripheralNerves, "Nerves", nil, nil, true, 6),
        .init(.skin, "Skin", nil, nil, false, 7), .init(.blood, "Blood", nil, nil, true, 7),
        .init(.systemic, "Systemic", nil, nil, false, 8)
    ]
}

/// A normalized anatomical plate with tappable labels. Dense landmarks (eye,
/// brain, ear) have separate targets outside the figure even on small iPhones.
struct AnatomyFigure: View {
    let region: BodyRegion
    let available: Set<BodyRegion>
    let accent: Color
    let select: (BodyRegion) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height
            ZStack {
                Canvas { context, _ in
                    context.scaleBy(x: w / 320, y: h / 368)
                    drawPlate(context)
                }.accessibilityHidden(true)
                if !typeSize.isAccessibilitySize {
                    ForEach(Landmark.all, id: \.region) { mark in
                        let active = mark.region == region
                        let measured = available.contains(mark.region)
                        Button { select(mark.region) } label: {
                            HStack(spacing: 2) {
                                if measured { Circle().fill(accent).frame(width: 5, height: 5) }
                                Text(mark.label).font(.caption2.weight(active ? .bold : .medium))
                                    .lineLimit(1).minimumScaleFactor(0.78)
                            }
                            .foregroundStyle(active ? .white : Color.atlasInk)
                            .padding(.horizontal, 4).padding(.vertical, 4)
                            .background(active ? Color.atlasCover : Color.atlasPaper, in: Capsule())
                            .overlay(Capsule().strokeBorder(active ? .clear : Color.atlasRule))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }.buttonStyle(.plain)
                            .accessibilityLabel(mark.region.title)
                            .accessibilityValue(measured ? "Documented finding" : "No mapped finding")
                            .accessibilityAddTraits(active ? .isSelected : [])
                            .accessibilityIdentifier("map-" + mark.region.rawValue)
                            .frame(width: w * 0.278, height: h * 0.104)
                            .position(x: (mark.right ? 0.86 : 0.14) * w, y: (20 + CGFloat(mark.row) * 40) * h / 368)
                    }
                }
            }
        }.aspectRatio(320 / 368.0, contentMode: .fit)
    }

    private func drawPlate(_ context: GraphicsContext) {
        let outline = Color.atlasMuted.opacity(0.72)
        func paint(_ path: Path, _ color: Color, width: CGFloat = 1) {
            context.fill(path, with: .color(color))
            context.stroke(path, with: .color(outline), lineWidth: width)
        }
        func organ(_ path: Path, _ site: BodyRegion) {
            let selected = site == region
            let present = available.contains(site)
            context.fill(path, with: .color(selected ? accent.opacity(0.88) : present ? accent.opacity(0.46) : Color.atlasMuted.opacity(0.17)))
            context.stroke(path, with: .color(selected || present ? accent : Color.atlasMuted), lineWidth: selected ? 1.8 : 0.7)
        }
        // Draw a continuous bilateral outline; the medial contour separates the legs.
        var half = Path()
        half.move(to: .init(x:160,y:18))
        func curve(_ x: CGFloat, _ y: CGFloat, _ cx: CGFloat, _ cy: CGFloat) {
            half.addQuadCurve(to: CGPoint(x:x,y:y), control: CGPoint(x:cx,y:cy))
        }
        curve(176,43,179,19); curve(169,58,176,50); curve(170,66,166,64)
        curve(190,72,185,68); curve(199,93,197,73); curve(205,135,199,107)
        curve(217,177,214,151); curve(220,194,222,184); curve(216,197,218,200)
        curve(207,183,209,192); curve(201,163,206,178); curve(187,125,193,149)
        curve(181,113,183,117); curve(180,147,176,128); curve(188,184,188,168)
        curve(185,222,189,203); curve(178,260,180,245); curve(176,296,181,279)
        curve(171,334,173,312); curve(178,346,173,337); curve(175,350,181,351)
        curve(161,349,166,352); curve(161,335,159,344); curve(163,294,163,315)
        curve(161,259,160,279); curve(160,218,162,239); curve(160,213,160,215)
        var body = half
        // Appending a reflected contour as separate filled halves leaves the midline open
        // for overlaid organs while maintaining the same normalized points on each side.
        let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 320, ty: 0)
        body.addPath(half.applying(mirror))
        paint(body, Color.atlasMuted.opacity(0.10))
        func closed(_ points: [(CGFloat, CGFloat)]) -> Path {
            Path { p in
                guard let first = points.first else { return }
                p.move(to: CGPoint(x:first.0,y:first.1))
                for v in points.dropFirst() { p.addLine(to: CGPoint(x:v.0,y:v.1)) }
                p.closeSubpath()
            }
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x:x, y:y, width:w, height:h))
        }
        organ(oval(148,23,24,17), .brain)
        organ(oval(151,41,4,2), .eye); organ(oval(166,41,4,2), .eye)
        organ(oval(142,42,3,8), .ear); organ(oval(175,42,3,8), .ear)
        var lung = Path()
        lung.move(to: .init(x:155,y:82))
        lung.addQuadCurve(to:.init(x:139,y:120),control:.init(x:140,y:86))
        lung.addQuadCurve(to:.init(x:155,y:119),control:.init(x:138,y:134))
        lung.addQuadCurve(to:.init(x:155,y:82),control:.init(x:159,y:102))
        organ(lung,.lung); organ(lung.applying(mirror),.lung)
        organ(closed([(158,105),(163,101),(169,104),(174,102),(175,111),(167,121),(160,115)]), .heart)
        organ(closed([(141,130),(158,129),(174,133),(166,139),(151,147),(141,143)]), .liver)
        organ(oval(139,148,7,13), .kidney); organ(oval(174,148,7,13), .kidney)
        organ(Path(roundedRect: CGRect(x:147,y:153,width:26,height:28),cornerRadius:7),.gut)
        for i in 0..<4 {
            var fold = Path()
            let y = 158 + CGFloat(i) * 5
            fold.move(to: .init(x:151,y:y))
            fold.addQuadCurve(to: .init(x:169,y:y),control: .init(x:161,y:y+5))
            context.stroke(fold, with:.color(outline), lineWidth: 0.7)
        }
        organ(oval(155,188,10,11),.bladder)
        for mark in Landmark.all where available.contains(mark.region) || mark.region == region {
            guard let point = mark.point else { continue }
            let selected = mark.region == region
            let anchor = CGPoint(x: mark.right ? 239 : 81, y: 20 + CGFloat(mark.row) * 40)
            var lead = Path()
            lead.move(to:point); lead.addLine(to: CGPoint(x:mark.right ? 205 : 115, y:point.y)); lead.addLine(to: anchor)
            context.stroke(lead, with: .color(accent.opacity(selected ? 0.94 : 0.5)), lineWidth: selected ? 1.4 : 0.8)
            let r: CGFloat = selected ? 3.6 : 2.4
            context.fill(oval(point.x-r, point.y-r, r*2,r*2), with:.color(accent))
        }
    }
}
