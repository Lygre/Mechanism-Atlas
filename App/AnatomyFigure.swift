import AtlasCore
import SwiftUI

// A registration point identifies a structure, not a drug concentration or a
// measured binding site. The final row has no point because it describes a person.
private struct Landmark: Identifiable {
    let id: BodyRegion
    let label: String
    let x, y: CGFloat
    let right: Bool
    let row: Int

    init(_ id: BodyRegion, _ label: String, _ x: CGFloat, _ y: CGFloat, _ right: Bool, _ row: Int) {
        self.id = id
        self.label = label
        self.x = x
        self.y = y
        self.right = right
        self.row = row
    }

    static let all: [Landmark] = [
        .init(.brain, "Brain", 180, 31, false, 0), .init(.eye, "Eye", 201, 48, true, 0),
        .init(.ear, "Ear", 163, 51, false, 1), .init(.endocrine, "Endocrine", 196, 87, true, 1),
        .init(.lung, "Lungs", 164, 129, false, 2), .init(.heart, "Heart", 201, 144, true, 2),
        .init(.liver, "Liver", 171, 178, false, 3), .init(.kidney, "Kidneys", 217, 198, true, 3),
        .init(.gut, "Gut", 176, 226, false, 4), .init(.reproductive, "Reproductive", 205, 253, true, 4),
        .init(.bladder, "Bladder", 190, 268, false, 5), .init(.peripheralNerves, "Nerves", 230, 303, true, 5),
        .init(.muscle, "Muscle", 165, 339, false, 6), .init(.vessels, "Vessels", 214, 363, true, 6),
        .init(.skin, "Skin", 154, 433, false, 7), .init(.blood, "Blood", 212, 449, true, 7)
    ]
}

struct AnatomyFigure: View {
    let region: BodyRegion
    let available: Set<BodyRegion>
    let system: BodySystem?
    let select: (BodyRegion) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scale: CGFloat = 1
    @State private var pan = CGSize.zero
    @GestureState private var magnification: CGFloat = 1
    @GestureState private var drag = CGSize.zero

    private var zoom: CGFloat { min(max(1, scale * magnification), 3) }
    private var marks: [Landmark] { Landmark.all.filter { system == nil || $0.id.system == system } }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let shift = bounded(CGSize(width: pan.width + drag.width, height: pan.height + drag.height), geo.size)
                ZStack {
                    Canvas { context, _ in
                        context.scaleBy(x: w / 380, y: h / 530)
                        drawPlate(context)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { location in
                        let x = location.x * 380 / w, y = location.y * 530 / h
                        if let match = marks.min(by: { distance($0, x, y) < distance($1, x, y) }),
                           distance(match, x, y) < 34 {
                            select(match.id)
                        }
                    }.accessibilityHidden(true)
                    if !typeSize.isAccessibilitySize {
                        ForEach(marks) { mark in
                            callout(mark)
                                .frame(width: w * 0.27, height: h * 0.107)
                                .position(x: (mark.right ? 0.86 : 0.14) * w,
                                          y: (32 + CGFloat(mark.row) * 61) * h / 530)
                        }
                    }
                }
                .scaleEffect(zoom).offset(shift)
                .simultaneousGesture(MagnifyGesture().updating($magnification) { value, state, _ in
                    state = value.magnification
                }.onEnded {
                    scale = min(3, max(1, scale * $0.magnification))
                    if scale == 1 { pan = .zero }
                })
                .gesture(DragGesture().updating($drag) { value, state, _ in
                    state = value.translation
                }.onEnded {
                    pan = bounded(CGSize(width: pan.width + $0.translation.width,
                                         height: pan.height + $0.translation.height), geo.size)
                }, including: scale > 1 ? .all : .subviews)
            }.aspectRatio(380 / 530.0, contentMode: .fit).clipped()
            if system == nil || system == .systemic {
                Button { select(.systemic) } label: {
                    Label("Whole-person findings", systemImage: region == .systemic ? "checkmark.circle.fill" : "person")
                        .font(.subheadline.weight(.medium)).frame(minHeight: 42)
                }.buttonStyle(.plain).foregroundStyle(Color.atlasGreen).accessibilityIdentifier("map-systemic")
            }
            HStack(spacing: 16) {
                Label("Mapped finding", systemImage: "circle.fill").font(.caption2).foregroundStyle(Color.atlasGreen)
                Spacer()
                Button { scale = max(1, scale - 0.5); if scale == 1 { pan = .zero } } label: {
                    Image(systemName: "minus.magnifyingglass")
                }.disabled(scale <= 1).accessibilityLabel("Zoom out on body")
                Button { scale = 1; pan = .zero } label: { Text(zoom, format: .percent.precision(.fractionLength(0))) }
                    .font(.caption.monospacedDigit()).accessibilityLabel("Reset body zoom")
                Button { scale = min(3, scale + 0.5) } label: { Image(systemName: "plus.magnifyingglass") }
                    .disabled(scale >= 3).accessibilityLabel("Zoom in on body")
            }.buttonStyle(.borderless).frame(minHeight: 38)
        }.onChange(of: system) { scale = 1; pan = .zero }
    }

    private func distance(_ point: Landmark, _ x: CGFloat, _ y: CGFloat) -> CGFloat {
        hypot(point.x - x, point.y - y)
    }

    private func bounded(_ value: CGSize, _ size: CGSize) -> CGSize {
        let dx = size.width * (zoom - 1) / 2, dy = size.height * (zoom - 1) / 2
        return CGSize(width: max(-dx, min(dx, value.width)), height: max(-dy, min(dy, value.height)))
    }

    private func callout(_ mark: Landmark) -> some View {
        let active = mark.id == region
        let measured = available.contains(mark.id)
        return Button { select(mark.id) } label: {
            HStack(spacing: 4) {
                if measured { Circle().fill(active ? Color.white : Color.atlasGreen).frame(width: 6, height: 6) }
                Text(mark.label).font(.caption.weight(active || measured ? .bold : .regular))
                    .lineLimit(1).minimumScaleFactor(0.72)
            }.foregroundStyle(active ? .white : Color.atlasInk)
                .padding(.horizontal, 6).padding(.vertical, 6)
                .background(active ? Color.atlasCover : measured ? Color.atlasGreen.opacity(0.1) : Color.atlasPaper, in: Capsule())
                .overlay(Capsule().strokeBorder(active ? Color.atlasGreen : Color.atlasRule))
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(mark.id.title)
            .accessibilityValue(measured ? "Mapped finding" : "No mapped finding")
            .accessibilityAddTraits(active ? .isSelected : [])
            .accessibilityIdentifier("map-" + mark.id.rawValue)
    }

    private func drawPlate(_ context: GraphicsContext) {
        let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 380, ty: 0)
        var half = Path()
        half.move(to: .init(x: 190, y: 10))
        func curve(_ x: CGFloat, _ y: CGFloat, _ cx: CGFloat, _ cy: CGFloat) {
            half.addQuadCurve(to: CGPoint(x:x,y:y), control: CGPoint(x:cx,y:cy))
        }
        curve(216,44,219,10); curve(211,61,221,49); curve(202,73,208,68)
        curve(203,84,200,78); curve(234,96,212,90); curve(246,129,247,100)
        curve(254,175,248,153); curve(267,247,265,205); curve(272,268,271,257)
        curve(268,293,274,285); curve(260,292,264,297); curve(255,269,255,280)
        curve(251,274,249,283); curve(253,249,251,260); curve(235,186,240,222)
        curve(228,156,231,167); curve(223,196,221,181); curve(235,254,231,224)
        curve(227,353,241,287); curve(226,382,224,366); curve(215,476,234,414)
        curve(226,499,213,487); curve(226,510,235,508); curve(202,509,221,515)
        curve(200,473,200,499); curve(199,395,200,430); curve(195,355,196,375)
        curve(190,286,193,310)
        var outline = half
        outline.addPath(half.applying(mirror))
        context.fill(outline, with: .linearGradient(Gradient(colors: [.atlasMuted.opacity(0.15), .atlasMuted.opacity(0.05), .atlasMuted.opacity(0.15)]),
                                                    startPoint: CGPoint(x: 130, y: 100), endPoint: CGPoint(x: 250, y: 100)))
        context.stroke(outline, with: .color(Color.atlasMuted.opacity(0.64)), lineWidth: 1.2)
        func detail(_ name: String, _ organ: BodyRegion, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                    reflected: Bool = false) {
            var layer = context
            if reflected { layer.concatenate(mirror) }
            layer.opacity = system == nil || organ.system == system ? 1 : 0.14
            layer.draw(Image("organ-" + name), in: CGRect(x: x, y: y, width: w, height: h))
        }
        func tract(_ points: [(CGFloat,CGFloat)], _ color: Color, _ width: CGFloat, _ opacity: Double = 1) {
            var line = Path()
            line.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            context.stroke(line, with: .color(color.opacity(opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        let nerves = Color(red: 0.8, green: 0.56, blue: 0.18)
        let artery = Color(red: 0.72, green: 0.25, blue: 0.21)
        let vein = Color(red: 0.25, green: 0.49, blue: 0.64)
        let bloodOpacity = system == .cardiovascular || system == .immune ? 1.0 : system == nil ? 0.66 : 0.16
        let nerveOpacity = system == .nervous ? 1.0 : system == nil ? 0.6 : 0.15
        tract([(190,42),(190,229)],nerves,4,nerveOpacity)
        detail("muscle", .muscle, 150, 274, 36, 100)
        detail("shin", .muscle, 154, 374, 25, 107)
        for sign in [-1.0,1.0] as [CGFloat] {
            func x(_ amount: CGFloat) -> CGFloat { 190 + sign * amount }
            let arm: [(CGFloat, CGFloat)] = [(x(7),90),(x(43),107),(x(54),175),(x(70),250),(x(72),281)]
            let leg: [(CGFloat, CGFloat)] = [(x(3),226),(x(22),287),(x(22),357),(x(18),415),(x(17),485)]
            tract(arm, artery, 2.5, bloodOpacity)
            tract(leg, artery, 2.6, bloodOpacity)
            tract(leg.map { ($0.0+3*sign,$0.1) }, vein, 2.1, bloodOpacity)
            tract(arm.map { ($0.0+3*sign,$0.1) }, vein, 1.9, bloodOpacity)
            tract([(x(6),45),(x(7),103),(x(3),150),(x(3),226)], sign == 1 ? artery : vein, 3, bloodOpacity)
            tract([(x(1),81),(x(39),111),(x(51),173),(x(63),234),(x(68),271)],nerves,1.6,nerveOpacity)
            tract([(x(1),217),(x(30),263),(x(33),305),(x(27),366),(x(24),441),(x(20),479)],nerves,1.6,nerveOpacity)
            for i in 0..<5 {
                let y = CGFloat(i)*21 + 268
                tract([(x(31),y),(x(38),y+14)],nerves,0.9,nerveOpacity)
            }
            context.fill(Path(ellipseIn: CGRect(x: x(10) - 4, y: 46, width: 8, height: 4)), with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(x: x(10) - 2, y: 46, width: 4, height: 4)), with: .color(.atlasCover))
        }
        detail("brain", .brain, 167, 13, 46, 32)
        detail("thyroid", .endocrine, 181, 76, 18, 17)
        detail("lung", .lung, 149, 94, 82, 79)
        detail("heart", .heart, 182, 114, 31, 56)
        detail("kidney", .kidney, 157, 185, 66, 56)
        detail("spleen", .blood, 211, 166, 13, 22)
        detail("stomach", .gut, 186, 169, 30, 30)
        detail("liver", .liver, 155, 163, 49, 32)
        detail("gut", .gut, 164, 199, 50, 49)
        var pelvis = context
        pelvis.opacity = system == nil || system == .reproductive ? 1 : 0.14
        pelvis.draw(Image("organ-pelvis"), in: CGRect(x: 169, y: 245, width: 42, height: 24))
        var urinary = context
        urinary.opacity = system == nil || system == .urinary ? 1 : 0.14
        urinary.clip(to: Path(CGRect(x: 174,y: 252,width: 32,height: 30)))
        urinary.draw(Image("organ-urinary"), in: CGRect(x: 155,y: 169,width: 70,height: 108))
        guard !typeSize.isAccessibilitySize else { return }
        for mark in marks {
            let selected = mark.id == region
            let mapped = available.contains(mark.id)
            let color = selected || mapped ? Color.atlasGreen : Color.atlasMuted
            let end = CGFloat(mark.right ? 289 : 91)
            tract([(mark.x,mark.y),(mark.right ? 247 : 133,mark.y),(end,32+CGFloat(mark.row)*61)],
                  color,selected ? 1.6 : 0.85,selected ? 1 : mapped ? 0.72 : 0.32)
            if mapped || selected {
                let radius: CGFloat = selected ? 5 : 3
                let pin = Path(ellipseIn: CGRect(x: mark.x-radius,y: mark.y-radius,width: radius*2,height: radius*2))
                context.fill(pin, with: .color(color))
                context.stroke(pin, with: .color(.white), lineWidth: 1.3)
            }
        }
    }
}
