import AtlasCore
import SwiftUI

enum ReaderRoute: Hashable, Identifiable {
    case claim(String)
    case node(String)
    var id: Self { self }
}

struct EvidenceReader: View {
    let atlas: Atlas
    let initial: ReaderRoute
    let drugID: String
    @State private var path: [ReaderRoute] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack(path: $path) {
            page(initial)
                .navigationDestination(for: ReaderRoute.self) { page($0) }
        }
        #if os(macOS)
        .frame(minWidth: 500, minHeight: 460)
        #endif
    }

    private func page(_ route: ReaderRoute) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch route {
                case .claim(let id):
                    if let claim = atlas.trace(drugID).first(where: { $0.id == id }) { claimDetails(claim) }
                case .node(let id): nodeDetails(id)
                }
            }.padding(22).frame(maxWidth: 760, alignment: .leading).frame(maxWidth: .infinity)
        }
        .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
        .navigationTitle(title(route))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("close-reader")
            }
        }
    }

    private func title(_ route: ReaderRoute) -> String {
        if case .claim = route { return "Connection evidence" }
        return "Explore node"
    }

    @ViewBuilder private func claimDetails(_ claim: Claim) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            BookLabel(text: claim.branch + " · " + claim.stage.rawValue).foregroundStyle(Color.atlasGreen)
            Text("\(atlas.label(claim.from)) \(claim.predicate) \(atlas.label(claim.to))")
                .font(.system(.title2, design: .serif, weight: .medium))
            Text(claim.scope).font(.subheadline).foregroundStyle(Color.atlasMuted)
        }
        VStack(alignment: .leading, spacing: 7) {
            Text(claim.strength.rawValue).font(.headline)
            Text(claim.rationale)
            if claim.hasChallenge { Label("Conflicting findings", systemImage: "arrow.triangle.branch").font(.subheadline) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14)
            .background(Color.atlasGreen.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
        Text("Study findings").font(.headline).accessibilityAddTraits(.isHeader)
        ForEach(Array(claim.evidence.enumerated()), id: \.offset) { _, evidence in
            if let source = atlas.sources[evidence.source] { evidenceCard(evidence, source: source) }
        }
        Text("Explore this connection").font(.headline)
        navigationButton(atlas.label(claim.from), route: .node(claim.from))
        navigationButton(atlas.label(claim.to), route: .node(claim.to))
        if let event = claim.event { navigationButton(atlas.label(event), route: .node(event)) }
    }

    private func evidenceCard(_ evidence: Evidence, source: Source) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            BookLabel(text: evidence.stance.rawValue + " · " + evidence.directness.rawValue).foregroundStyle(Color.atlasGreen)
            info("What was measured", evidence.measure)
            info("Study setting", evidence.system)
            info("Result", evidence.result)
            Divider()
            Link(destination: source.url) {
                Label(source.title, systemImage: "arrow.up.right.square").font(.subheadline.weight(.semibold))
            }
            Text(evidence.locator).font(.caption).foregroundStyle(Color.atlasMuted)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.atlasRule))
    }

    private func info(_ heading: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(heading).font(.caption.weight(.semibold)).foregroundStyle(Color.atlasMuted)
            Text(value).font(.body)
        }.accessibilityElement(children: .combine)
    }

    @ViewBuilder private func nodeDetails(_ id: String) -> some View {
        BookLabel(text: atlas.drugs[id]?.role ?? atlas.nodes[id]?.kind ?? "Node").foregroundStyle(Color.atlasGreen)
        Text(atlas.label(id)).font(.system(.largeTitle, design: .serif))
        Text(atlas.drugs[id]?.summary ?? atlas.nodes[id]?.definition ?? "")
        Text("Documented connections").font(.headline)
        ForEach(atlas.related(to: id, for: drugID)) { claim in
            navigationButton("\(atlas.label(claim.from)) \(claim.predicate) \(atlas.label(claim.to))",
                             route: .claim(claim.id), detail: claim.scope)
        }
    }

    private func navigationButton(_ text: String, route: ReaderRoute, detail: String? = nil) -> some View {
        Button {
            if route == initial { path.removeAll() }
            else if let index = path.firstIndex(of: route) { path = Array(path.prefix(index + 1)) }
            else { path.append(route) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(text).multilineTextAlignment(.leading)
                    if let detail { Text(detail).font(.caption).foregroundStyle(Color.atlasMuted) }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption)
            }.padding(.vertical, 5).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct AssessmentLabel: View {
    let claim: Claim
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: claim.strength == .wellSupported ? "checkmark.seal" :
                    claim.strength == .limited ? "circle.lefthalf.filled" : "questionmark.circle")
            Text(claim.strength.rawValue)
            if claim.hasChallenge { Image(systemName: "arrow.triangle.branch").accessibilityLabel("Conflicting evidence") }
            Image(systemName: "chevron.right").font(.caption2).accessibilityHidden(true)
        }
        .font(.caption.weight(.medium)).foregroundStyle(Color.atlasGreen)
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(Color.atlasGreen.opacity(0.08), in: Capsule())
    }
}
