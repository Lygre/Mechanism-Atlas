import AtlasCore
import SwiftUI

private extension Stage {
    var symbol: String {
        switch self {
        case .target: "scope"
        case .signaling: "waveform.path"
        case .tissue: "square.3.layers.3d"
        case .clinical: "person"
        }
    }
}

/// Stage selection synchronizes the two sides. Each drawn arrow represents one
/// documented claim. Unconnected endpoints never acquire an inferred causal edge.
struct PathwayStudy: View {
    let atlas: Atlas
    let drugIDs: [String]
    let wide: Bool
    var obscured = false
    let read: (ReaderRoute) -> Void
    @State private var selected: PathwayStep.ID?
    @State private var branch: String?
    @State private var playing = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var groups: [ComparisonGroup] {
        guard let first = drugIDs.first else { return [] }
        return atlas.pathway(for: first, alongside: drugIDs.dropFirst().first)
    }

    private var steps: [PathwayStep] {
        guard let first = drugIDs.first else { return [] }
        return atlas.pathwaySteps(for: first, alongside: drugIDs.dropFirst().first, branch: branch)
    }

    private var stepIndex: Int {
        steps.firstIndex { $0.id == selected } ?? 0
    }

    private var stage: Stage {
        guard steps.indices.contains(stepIndex) else { return .target }
        return steps[stepIndex].id.stage
    }

    var body: some View {
        let branches = Array(Set(groups.map(\.branch))).sorted()
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Mechanism pathway").font(.system(.title2, design: .serif, weight: .semibold))
                Spacer()
                if branches.count > 1 {
                    Menu {
                        Button("All branches") { branch = nil }
                        ForEach(branches, id: \.self) { item in Button(item) { branch = item } }
                    } label: { Label(branch ?? "All branches", systemImage: "line.3.horizontal.decrease") }
                        .font(.subheadline)
                }
            }
            stageControl
            if steps.indices.contains(stepIndex) {
                let step = steps[stepIndex]
                if let endpoint = step.id.endpoint {
                    HStack(alignment: .firstTextBaseline) {
                        Text(step.id.branch ?? "").font(.headline)
                        Spacer()
                        Menu {
                            ForEach(steps.filter { $0.id.stage == stage }) { choice in
                                Button(choice.id.branch.map { $0 + " · " + atlas.label(choice.id.endpoint ?? "") } ?? stage.rawValue) {
                                    playing = false
                                    selected = choice.id
                                }
                            }
                        } label: {
                            Label(atlas.label(endpoint), systemImage: "point.3.filled.connected.trianglepath.dotted")
                                .font(.subheadline).multilineTextAlignment(.trailing)
                        }
                    }
                    let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 12)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                    layout {
                        if let first = drugIDs.first { column(step.left, peer: step.right, drugID: first, color: .atlasGreen) }
                        if let second = drugIDs.dropFirst().first { column(step.right, peer: step.left, drugID: second, color: Color("Copper")) }
                    }
                } else {
                    Label("This edition has no documented \(stage.rawValue.lowercased()) step for this selection.", systemImage: "ellipsis.circle")
                        .font(.callout).foregroundStyle(Color.atlasMuted).padding(.vertical, 12)
                }
            }
        }
        .onChange(of: branches) { _, current in
            if let branch, !current.contains(branch) { self.branch = nil }
        }
        .onChange(of: drugIDs) { playing = false }
        .onChange(of: branch) { playing = false }
        .onChange(of: obscured) { if obscured { playing = false } }
        .onChange(of: scenePhase) { if scenePhase != .active { playing = false } }
        .onDisappear { playing = false }
        .task(id: playing) {
            guard playing else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                guard stepIndex < steps.count - 1 else { playing = false; return }
                advance(by: 1)
            }
        }
    }

    private var stageControl: some View {
        VStack(alignment: .leading, spacing: 12) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 4))
            layout {
                ForEach(Stage.allCases, id: \.self) { item in
                    Button {
                        playing = false
                        selected = steps.first { $0.id.stage == item }?.id
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: item.symbol).font(.title3)
                            Text(item.rawValue).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
                        }
                        .foregroundStyle(stage == item ? Color.white : Color.white.opacity(0.79))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .padding(.vertical, 4)
                        .background(stage == item ? Color.white.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 8))
                        // The center falls between the glyph and caption on Mac.
                        // Give inactive stages the same hit area as the filled one.
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(stage == item ? .isSelected : [])
                        .accessibilityIdentifier("stage-" + item.rawValue)
                }
            }
            Divider().overlay(Color.white.opacity(0.36))
            HStack(spacing: 14) {
                Button {
                    if !playing && stepIndex == steps.count - 1 { selected = steps.first?.id }
                    playing.toggle()
                } label: { Label(playing ? "Pause" : "Play pathway", systemImage: playing ? "pause.fill" : "play.fill") }
                    .accessibilityIdentifier("pathway-play")
                Spacer()
                Text("\(stepIndex + 1) / \(steps.count)")
                    .font(.caption.monospacedDigit())
                    .accessibilityLabel("Step \(stepIndex + 1) of \(steps.count)").accessibilityIdentifier("step-count")
                Button { playing = false; advance(by: -1) } label: { Image(systemName: "chevron.left") }
                    .disabled(stepIndex == 0).accessibilityLabel("Previous step")
                Button { playing = false; advance(by: 1) } label: { Image(systemName: "chevron.right") }
                    .disabled(stepIndex >= steps.count - 1).accessibilityLabel("Next step").accessibilityIdentifier("next-step")
            }.buttonStyle(.borderless).font(.subheadline.weight(.semibold)).tint(.white)
        }.padding(14).foregroundStyle(.white).background(Color.atlasCover, in: RoundedRectangle(cornerRadius: 14))
    }

    private func advance(by delta: Int) {
        let next = stepIndex + delta
        guard steps.indices.contains(next) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) { selected = steps[next].id }
    }

    private func open(_ route: ReaderRoute) {
        playing = false
        read(route)
    }

    private func column(_ claims: [Claim], peer: [Claim], drugID: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            BookLabel(text: atlas.label(drugID)).foregroundStyle(color)
            if claims.isEmpty {
                if drugIDs.count == 2, let paired = peer.first(where: { $0.directlyCompares(drugIDs[0], drugIDs[1]) }) {
                    Button("Read paired finding") { open(.claim(paired.id)) }
                } else {
                    Text("No matching finding in this edition.").font(.callout).foregroundStyle(Color.atlasMuted)
                }
            }
            ForEach(claims) { claim in
                if claim.id != claims.first?.id { Divider() }
                VStack(alignment: .leading, spacing: 0) {
                    node(claim.from, color: color)
                    HStack(spacing: 10) {
                        DirectedLine(color: color, moving: playing && !reduceMotion)
                            .frame(width: 32, height: 46).accessibilityHidden(true)
                        Button { open(.claim(claim.id)) } label: {
                            Text(claim.predicate).multilineTextAlignment(.leading).font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Color.atlasCard, in: Capsule())
                        }.buttonStyle(.plain).foregroundStyle(color).accessibilityLabel("Evidence, " + claim.predicate)
                            .accessibilityIdentifier("edge-" + claim.id)
                    }
                    node(claim.to, color: color)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.065))
                }
                Text(claim.scope).font(.caption).foregroundStyle(Color.atlasMuted)
                let next = atlas.continuations(of: claim, for: drugID)
                if !next.isEmpty {
                    Text("Connected findings").font(.caption.weight(.semibold)).foregroundStyle(Color.atlasMuted)
                    ForEach(next) { edge in
                        Button {
                            playing = false
                            branch = nil
                            selected = atlas.pathwaySteps(for: drugIDs[0], alongside: drugIDs.dropFirst().first)
                                .first { ($0.left + $0.right).contains { $0.id == edge.id } }?.id
                        } label: {
                            Label(atlas.label(edge.from) + " " + edge.predicate + " " + atlas.label(edge.to),
                                  systemImage: "arrow.turn.down.right")
                                .font(.subheadline).multilineTextAlignment(.leading)
                        }.buttonStyle(.plain).foregroundStyle(color)
                    }
                }
                Button { open(.claim(claim.id)) } label: { AssessmentLabel(claim: claim) }.buttonStyle(.plain)
            }
        }.padding(15).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
    }

    private func node(_ id: String, color: Color) -> some View {
        Button { open(.node(id)) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: atlas.drugs[id] == nil ? stage.symbol : "atom")
                    .foregroundStyle(color).frame(width: 32, height: 32)
                    .background(Color.atlasCard, in: Circle())
                    .overlay(Circle().strokeBorder(color.opacity(0.42)))
                Text(atlas.label(id)).multilineTextAlignment(.leading).font(.body.weight(.medium))
            }
        }.buttonStyle(.plain).accessibilityLabel("Explore \(atlas.label(id))").accessibilityIdentifier("node-" + id)
    }
}

/// Motion follows the edge being read; its speed carries no pharmacokinetic meaning.
private struct DirectedLine: View {
    let color: Color
    let moving: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: !moving)) { clock in
            Canvas { context, size in
                let x = size.width / 2
                let bottom = size.height - 3
                var line = Path()
                line.move(to: CGPoint(x: x, y: 2)); line.addLine(to: CGPoint(x: x, y: bottom))
                line.move(to: CGPoint(x: x - 4, y: bottom - 5)); line.addLine(to: CGPoint(x: x, y: bottom))
                line.addLine(to: CGPoint(x: x + 4, y: bottom - 5))
                context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                if moving {
                    let phase = clock.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                    let pulse = CGRect(x: x - 3, y: 1 + phase * (bottom - 6), width: 6, height: 6)
                    context.fill(Path(ellipseIn: pulse), with: .color(color))
                }
            }
        }
    }
}
