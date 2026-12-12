import AtlasCore
import SwiftUI

enum StudyTopic: String, CaseIterable, Identifiable {
    case anatomy, pathway, molecule, evidence
    var id: Self { self }
    var title: String {
        switch self {
        case .anatomy: "Body map"
        case .pathway: "Mechanism"
        case .molecule: "Molecule"
        case .evidence: "Evidence"
        }
    }
    var symbol: String {
        switch self {
        case .molecule: "atom"
        case .pathway: "point.3.connected.trianglepath.dotted"
        case .anatomy: "figure.stand"
        case .evidence: "text.book.closed"
        }
    }
}

struct TopicPicker: View {
    @Binding var selection: StudyTopic
    let wide: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = typeSize.isAccessibilitySize ? 1 : wide ? StudyTopic.allCases.count : 2
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 4) {
            ForEach(StudyTopic.allCases) { topic in
                let selected = selection == topic
                Button { selection = topic } label: {
                    Label(topic.title, systemImage: topic.symbol)
                        .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Color.white : Color.atlasInk)
                        .background(selected ? Color.atlasCover : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("topic-" + topic.rawValue)
            }
        }.padding(3).studyCard()
    }
}

/// Keep the organ and layer in the parent. Leaving the map for another section
/// or a full-window molecule and returning must preserve the student's place.
struct DrugInspector: View {
    let libraries: StudyLibraries
    let drugID: String
    let origin: StudyOrigin
    @State private var topic = StudyTopic.anatomy
    @State private var reading: ReaderRoute?
    @State private var layer: AnatomyLayer
    @State private var region: BodyRegion?
    @State private var focusedTarget: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(libraries: StudyLibraries, drugID: String, origin: StudyOrigin) {
        self.libraries = libraries
        self.drugID = drugID
        self.origin = origin
        let anatomy = libraries.anatomy.entry(for: drugID)
        switch origin {
        case .library:
            _layer = State(initialValue: anatomy?.initialLayer ?? .humanEffect)
        case .region(let organ, let evidence):
            _region = State(initialValue: organ)
            _layer = State(initialValue: evidence)
        case .target(let id):
            _layer = State(initialValue: .targetDistribution)
            _focusedTarget = State(initialValue: id)
        }
    }

    var body: some View {
        let atlas = libraries.atlas
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760 && !typeSize.isAccessibilitySize
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let drug = atlas.drugs[drugID], let anatomy = libraries.anatomy.entry(for: drugID) {
                        TopicPicker(selection: $topic, wide: wide)
                        switch topic {
                        case .anatomy:
                            AnatomyStudy(libraries: libraries, drug: drug, anatomy: anatomy, wide: wide,
                                         layer: $layer, selection: $region, targetID: $focusedTarget) { reading = $0 }
                        case .pathway:
                            Text(drug.summary).font(.body).fixedSize(horizontal: false, vertical: true)
                            let initial = anatomy.targets.first { $0.id == focusedTarget }?.claimID
                            PathwayStudy(atlas: atlas, drugID: drugID, initialClaim: initial, obscured: reading != nil) {
                                reading = $0
                            }
                        case .molecule:
                            MoleculePanel(drugID: drugID, library: libraries.molecules)
                        case .evidence:
                            EvidenceIndex(atlas: atlas, drug: drug, anatomy: anatomy) { reading = $0 }
                        }
                    }
                }.frame(maxWidth: 1100, alignment: .leading).padding(wide ? 24 : 14).frame(maxWidth: .infinity)
            }
        }
        .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
        .navigationTitle(atlas.label(drugID))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $reading) { route in EvidenceReader(atlas: atlas, initial: route, drugID: drugID) }
    }
}

private struct EvidenceIndex: View {
    let atlas: Atlas
    let drug: Drug
    let anatomy: DrugAnatomy
    let read: (ReaderRoute) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BookLabel(text: drug.collections.joined(separator: " · ")).foregroundStyle(Color.atlasGreen)
            Text(drug.name).font(.system(.title, design: .serif, weight: .medium))
            Text(drug.summary)
            DisclosureGroup("Classification and names") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(drug.listing?.subclass ?? drug.role).font(.headline)
                    if let listing = drug.listing, !listing.atc.isEmpty {
                        Text("ATC · " + listing.atc.joined(separator: " · ")).font(.callout.monospaced())
                    }
                    if !drug.aliases.isEmpty { Text(drug.aliases.joined(separator: ", ")) }
                    ForEach(drug.listing?.sources ?? [], id: \.self) { id in
                        if let source = atlas.sources[id] { Link(source.title, destination: source.url) }
                    }
                }.font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            }
            Text("Evidence by stage").font(.title2.weight(.semibold))
            Text("Each strength rating applies to the stated study setting. Select a finding for the method, result, limitations and sources.")
                .font(.callout).foregroundStyle(Color.atlasMuted)
            ForEach(Stage.allCases, id: \.self) { stage in
                let claims = atlas.trace(drug.id).filter { $0.stage == stage }
                if !claims.isEmpty {
                    Text(stage.rawValue).font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(claims) { claim in
                        Button { read(.claim(claim.id)) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("\(atlas.label(claim.from)) \(claim.predicate) \(atlas.label(claim.to))")
                                    .multilineTextAlignment(.leading)
                                AssessmentLabel(claim: claim)
                            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).studyCard()
                        }.buttonStyle(.plain).accessibilityIdentifier("evidence-" + claim.id)
                    }
                }
            }
            DisclosureGroup("Sources for this study") {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(anatomy.reviewSources, id: \.url) { Link($0.title, destination: $0.url) }
                }.font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            }
        }
    }
}
