import AtlasCore
import SwiftUI

enum ReaderRoute: Hashable {
    case claim(String)
    case node(String)
}

private enum ComparisonSheet: Identifiable {
    case picker(left: Bool)
    case reader(ReaderRoute)

    var id: String {
        switch self {
        case .picker(let left): "picker-\(left)"
        case .reader(let route): "reader-\(route)"
        }
    }
}

struct ComparisonView: View {
    let libraries: StudyLibraries
    private var atlas: Atlas { libraries.atlas }
    let route: PairRoute
    @State private var leftID: String
    @State private var rightID: String
    @State private var branch: String?
    @State private var sheet: ComparisonSheet?
    @State private var topic = StudyTopic.pathway
    @Environment(\.dynamicTypeSize) private var typeSize

    init(libraries: StudyLibraries, route: PairRoute) {
        self.libraries = libraries
        self.route = route
        _leftID = State(initialValue: route.left)
        _rightID = State(initialValue: route.right)
    }

    var body: some View {
        let groups = atlas.compare(leftID, rightID)
        let branches = Array(Set(groups.map(\.branch))).sorted()
        GeometryReader { geometry in
            let wide = geometry.size.width >= 670 && !typeSize.isAccessibilitySize
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16, pinnedViews: [.sectionHeaders]) {
                    if let guide = atlas.edition.collections.first(where: { $0.name == route.collection }),
                       Set(guide.featured) == Set([leftID, rightID]) {
                        Text(guide.question).font(.system(.title2, design: .serif, weight: .medium))
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                    }
                    Section {
                        TopicPicker(selection: $topic, topics: [.pathway, .anatomy, .evidence])
                        switch topic {
                        case .pathway:
                            PathwayStudy(atlas: atlas, drugIDs: [leftID, rightID], wide: wide, obscured: sheet != nil) { sheet = .reader($0) }
                        case .anatomy:
                            AnatomyStudy(libraries: libraries, drugIDs: [leftID, rightID], wide: wide) { sheet = .reader($0) }
                        case .evidence, .molecule:
                            branchPicker(branches)
                            ForEach(groups.filter { branch == nil || $0.branch == branch }) { group in
                                traceGroup(group, wide: wide)
                            }
                        }
                    } header: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) { pairButtons }
                            VStack(alignment: .leading, spacing: 4) { pairButtons }
                        }
                        .padding(.vertical, 6).frame(maxWidth: .infinity).background(Color.atlasPaper)
                    }
                }.frame(maxWidth: 1080, alignment: .leading)
                    .padding(.horizontal, wide ? 28 : 16).padding(.bottom, 28).frame(maxWidth: .infinity)
            }
        }
        .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
        .navigationTitle(comparisonTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            Button {
                (leftID, rightID) = (rightID, leftID)
            } label: { Label("Swap substances", systemImage: "arrow.left.arrow.right") }
                .accessibilityIdentifier("swap-pair")
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .picker(let left):
                SubstancePicker(atlas: atlas, selected: left ? leftID : rightID, excluded: left ? rightID : leftID,
                                initialCollection: nil) { drug in
                    if left { leftID = drug.id } else { rightID = drug.id }
                    if let selected = branch, !atlas.compare(leftID, rightID).contains(where: { $0.branch == selected }) {
                        branch = nil
                    }
                }
            case .reader(let route):
                EvidenceReader(atlas: atlas, initial: route, pair: [leftID, rightID])
            }
        }
    }

    private var comparisonTitle: String {
        let other = Set(atlas.drugs[rightID]?.collections ?? [])
        let shared = (atlas.drugs[leftID]?.collections ?? []).filter(other.contains)
        return shared.contains(route.collection) ? route.collection : shared.first ?? "Compare substances"
    }

    @ViewBuilder private var pairButtons: some View {
        pairMember(leftID, left: true)
        pairMember(rightID, left: false)
    }

    private func pairMember(_ id: String, left: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            drugButton(id, left: left)
            NavigationLink(value: InspectorRoute(drugID: id)) {
                Label("Inspect", systemImage: "viewfinder")
            }.font(.caption.weight(.semibold)).accessibilityLabel("Inspect \(atlas.label(id))")
        }
    }

    private func drugButton(_ id: String, left: Bool) -> some View {
        Button { sheet = .picker(left: left) } label: {
            HStack(spacing: 8) {
                Circle().fill(left ? Color.atlasGreen : Color("Copper")).frame(width: 8, height: 8)
                Text(atlas.label(id)).font(.headline).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 44)
            .background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.atlasRule))
        }.buttonStyle(.plain)
            .accessibilityLabel("Change \(left ? "first" : "second") substance, \(atlas.label(id))")
            .accessibilityIdentifier(left ? "select-left" : "select-right")
    }

    private func branchPicker(_ names: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                branchButton(nil)
                ForEach(names, id: \.self) { branchButton($0) }
            }.padding(.vertical, 2)
        }.accessibilityLabel("Trace branches")
    }

    private func branchButton(_ value: String?) -> some View {
        let active = branch == value
        return Button { branch = value } label: {
            Text(value ?? "All branches").font(.subheadline.weight(active ? .semibold : .regular))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .foregroundStyle(active ? .white : Color.atlasInk)
                .background(active ? Color.atlasCover : Color.atlasCard, in: Capsule())
                .overlay(Capsule().strokeBorder(active ? .clear : Color.atlasRule))
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }

    private func traceGroup(_ group: ComparisonGroup, wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(group.branch).font(.headline)
                Spacer()
                Text(group.stage.rawValue).font(.caption.weight(.medium)).foregroundStyle(Color.atlasMuted)
            }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            ForEach(group.endpoints) { endpoint in
                if group.endpoints.count > 1 {
                    Text(atlas.label(endpoint.id)).font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.atlasMuted).accessibilityAddTraits(.isHeader)
                }
                if wide {
                    HStack(alignment: .top, spacing: 12) {
                        side(endpoint.left, drug: leftID, peer: endpoint.right)
                        side(endpoint.right, drug: rightID, peer: endpoint.left)
                    }
                } else {
                    VStack(spacing: 8) {
                        side(endpoint.left, drug: leftID, peer: endpoint.right)
                        side(endpoint.right, drug: rightID, peer: endpoint.left)
                    }
                }
            }
        }.padding(.vertical, 4)
    }

    private func side(_ claims: [Claim], drug: String, peer: [Claim]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            BookLabel(text: atlas.label(drug)).foregroundStyle(drug == leftID ? Color.atlasGreen : Color("Copper"))
            if claims.isEmpty {
                if let study = peer.first(where: { $0.directlyCompares(leftID, rightID) }) {
                    Text("The comparison study included \(atlas.label(drug)). Its result is described in the paired finding.")
                        .font(.subheadline).foregroundStyle(Color.atlasMuted)
                    Button("Read paired finding") { sheet = .reader(.claim(study.id)) }
                        .font(.subheadline.weight(.medium))
                } else {
                    Text("No matching evidence found in this review.").font(.subheadline).foregroundStyle(Color.atlasMuted)
                }
            }
            ForEach(claims) { claim in
                if claim.id != claims.first?.id { Divider() }
                VStack(alignment: .leading, spacing: 6) {
                    nodeButton(claim.from)
                    Button { sheet = .reader(.claim(claim.id)) } label: {
                        Label(claim.predicate, systemImage: "arrow.down.right")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.atlasGreen)
                            .padding(.vertical, 3)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Evidence: \(claim.predicate)")
                    .accessibilityIdentifier("edge-" + claim.id)
                    nodeButton(claim.to)
                    Text(claim.scope).font(.caption).foregroundStyle(Color.atlasMuted)
                    Button { sheet = .reader(.claim(claim.id)) } label: {
                        AssessmentLabel(claim: claim)
                    }.buttonStyle(.plain).accessibilityLabel("Inspect evidence, \(claim.strength.rawValue)" + (claim.hasChallenge ? ", conflicting findings" : ""))
                }
            }
        }
        .padding(13).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.atlasRule))
    }

    private func nodeButton(_ id: String) -> some View {
        Button { sheet = .reader(.node(id)) } label: {
            Text(atlas.label(id)).font(.body.weight(.medium)).multilineTextAlignment(.leading)
        }.buttonStyle(.plain).accessibilityLabel("Explore \(atlas.label(id))")
            .accessibilityIdentifier("node-" + id)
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
