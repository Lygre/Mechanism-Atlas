import SwiftUI
import AtlasCore

extension Color {
    static let atlasPaper = Color("Paper")
    static let atlasCard = Color("Card")
    static let atlasInk = Color("Ink")
    static let atlasMuted = Color("Muted")
    static let atlasRule = Color("Rule")
    static let atlasGreen = Color("Botanical")
    static let atlasCover = Color(red: 0.09, green: 0.19, blue: 0.17)
}

extension CollectionGuide {
    var accent: Color {
        switch name {
        case "Opioids": .atlasGreen
        case "Sedatives": Color("Iris")
        case "Stimulants": Color("Copper")
        case "Antidepressants": Color("Rose")
        case "Dissociatives": Color("Ocean")
        default: Color("Olive")
        }
    }
}

struct BookLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(.caption2.monospaced().weight(.semibold))
            .tracking(1.1)
    }
}

/// The cover echoes a branching, directed graph. The markings are decorative;
/// actual claim relationships are drawn from the edition on the mechanism page.
struct CoverDiagram: View {
    var body: some View {
        Canvas { context, size in
            let ink = Color(red: 0.65, green: 0.79, blue: 0.62)
            let scale = min(size.width / 220, size.height / 140)
            context.translateBy(x: size.width - 220 * scale, y: (size.height - 140 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let points = [CGPoint(x: 16,y: 103), CGPoint(x: 72,y: 73), CGPoint(x: 123,y: 91),
                          CGPoint(x: 113,y: 29), CGPoint(x: 166,y: 45), CGPoint(x: 203,y: 14),
                          CGPoint(x: 195,y: 98), CGPoint(x: 159,y: 128)]
            for (a,b) in [(0,1),(1,2),(1,3),(2,4),(3,4),(4,5),(4,6),(2,7)] {
                var segment = Path()
                segment.move(to: points[a]); segment.addLine(to: points[b])
                context.stroke(segment, with: .color(ink.opacity(0.7)), lineWidth: 1.4)
            }
            for (idx,p) in points.enumerated() {
                let r: CGFloat = [1,2,4].contains(idx) ? 7 : 4
                let node = Path(ellipseIn: CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
                context.fill(node, with: .color(.atlasCover))
                context.stroke(node, with: .color(ink), lineWidth: 1.6)
                if idx == 4 {
                    context.stroke(Path(ellipseIn: CGRect(x:p.x-13,y:p.y-13,width:26,height:26)),
                                   with: .color(ink.opacity(0.5)), lineWidth: 1)
                }
            }
        }.accessibilityHidden(true)
    }
}

extension View {
    func studyCard() -> some View {
        background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
    }

    @ViewBuilder func studySearch(_ query: Binding<String>, prompt: String) -> some View {
        #if os(iOS)
        searchable(text: query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
        #else
        searchable(text: query, prompt: Text(prompt))
        #endif
    }
}
