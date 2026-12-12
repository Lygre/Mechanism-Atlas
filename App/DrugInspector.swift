import AtlasCore
import SwiftUI

enum StudyTopic: String, Identifiable {
    case molecule = "Molecule"
    case pathway = "Pathway"
    case anatomy = "Body map"
    case evidence = "Evidence"

    var id: Self { self }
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
    let topics: [StudyTopic]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(topics) { topic in
                let selected = selection == topic
                Button { selection = topic } label: {
                    Label(topic.rawValue, systemImage: topic.symbol)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Color.white : Color.atlasInk)
                        .background(selected ? Color.atlasCover : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("topic-\(topic.id)")
            }
        }.padding(3).background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
    }
}

struct DrugInspector: View {
    let libraries: StudyLibraries
    let drugID: String
    let compare: (PairRoute) -> Void
    @State private var topic = StudyTopic.molecule
    @State private var choosingPeer = false
    @State private var reading: ReaderRoute?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let atlas = libraries.atlas
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let drug = atlas.drugs[drugID] {
                        VStack(alignment: .leading, spacing: 6) {
                            BookLabel(text: drug.collections.joined(separator: " · ")).foregroundStyle(Color.atlasGreen)
                            Text(drug.name).font(.system(.largeTitle, design: .serif, weight: .medium))
                            Text(drug.summary).font(.body)
                            if let listing = drug.listing {
                                DisclosureGroup("Classification & sources") {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(listing.subclass).font(.headline)
                                        if !listing.atc.isEmpty {
                                            Text("ATC · " + listing.atc.joined(separator: " · ")).font(.callout.monospaced())
                                        }
                                        if !drug.aliases.isEmpty { Text(drug.aliases.joined(separator: ", ")) }
                                        ForEach(listing.sources, id: \.self) { id in
                                            if let source = atlas.sources[id] { Link(source.title, destination: source.url) }
                                        }
                                    }.font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                        TopicPicker(selection: $topic, topics: [.molecule, .pathway, .anatomy])
                        switch topic {
                        case .molecule:
                            MoleculePanel(drugID: drugID, library: libraries.molecules)
                        case .pathway, .evidence:
                            PathwayStudy(atlas: atlas, drugIDs: [drugID], wide: false, obscured: choosingPeer || reading != nil) { reading = $0 }
                        case .anatomy:
                            AnatomyStudy(libraries: libraries, drugIDs: [drugID], wide: geometry.size.width >= 670 && !typeSize.isAccessibilitySize) { reading = $0 }
                        }
                    }
                }.frame(maxWidth: 920, alignment: .leading).padding(geometry.size.width < 670 ? 16 : 28).frame(maxWidth: .infinity)
            }
        }
        .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
        .navigationTitle("Drug inspector")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            Button { choosingPeer = true } label: { Label("Compare", systemImage: "rectangle.split.2x1") }
                .accessibilityIdentifier("inspector-compare")
        }
        .sheet(isPresented: $choosingPeer) {
            SubstancePicker(atlas: atlas, selected: nil, excluded: drugID, initialCollection: nil) { selected in
                compare(PairRoute(collection: atlas.drugs[drugID]?.collections.first ?? "", left: drugID, right: selected.id))
            }
        }
        .sheet(item: $reading) { route in EvidenceReader(atlas: atlas, initial: route, pair: [drugID]) }
    }
}

extension ReaderRoute: Identifiable {
    var id: Self { self }
}
