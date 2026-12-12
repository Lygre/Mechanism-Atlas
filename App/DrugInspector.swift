import AtlasCore
import SwiftUI

extension StudyTopic {
    var symbol: String {
        switch self {
        case .kinetics: "clock"
        case .molecule: "atom"
        case .pathway: "point.3.connected.trianglepath.dotted"
        case .anatomy: "figure.stand"
        case .evidence: "text.book.closed"
        }
    }
}

private struct TopicStyle: LabelStyle {
    let compact: Bool
    func makeBody(configuration: Configuration) -> some View {
        if compact { configuration.title }
        else { HStack(spacing: 5) { configuration.icon; configuration.title } }
    }
}

struct TopicPicker: View {
    @Binding var selection: StudyTopic
    let wide: Bool
    let fullTitle: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 4) {
            if typeSize.isAccessibilitySize {
                ForEach(StudyTopic.allCases) { topicButton($0) }
            } else if wide {
                HStack(spacing: 4) { ForEach(StudyTopic.allCases) { topicButton($0) } }
            } else {
                HStack(spacing: 4) { ForEach(StudyTopic.allCases.prefix(3)) { topicButton($0) } }
                HStack(spacing: 4) { ForEach(StudyTopic.allCases.suffix(2)) { topicButton($0) } }
            }
        }.padding(3).studyCard()
    }

    private func topicButton(_ topic: StudyTopic) -> some View {
        let selected = selection == topic
        return Button { selection = topic } label: {
            Label(!fullTitle && !typeSize.isAccessibilitySize && topic == .kinetics ? "Kinetics" : topic.title, systemImage: topic.symbol)
                .labelStyle(TopicStyle(compact: !wide && !typeSize.isAccessibilitySize))
                .accessibilityLabel(topic.title)
                .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? Color.white : Color.atlasInk)
                .background(selected ? Color.atlasCover : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(selected ? Color.atlasGreen : Color.clear, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("topic-" + topic.rawValue)
    }
}

/// Own the entire study for this presentation. Entering through a link,
/// search or Resume supplies the resolved snapshot before the first render.
struct DrugInspector: View {
    let libraries: StudyLibraries
    @State private var study: StudySnapshot
    @State private var plate: Result<MoleculePlate, Error>?
    @Environment(UserLibrary.self) private var userLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    init(libraries: StudyLibraries, initial: StudySnapshot) {
        self.libraries = libraries
        _study = State(initialValue: initial)
    }

    private var drugID: String { study.drugID }

    var body: some View {
        Group {
            if study.topic == .molecule && study.molecule.inspecting {
                MoleculePanel(record: plate, state: $study.molecule)
            } else {
                page
            }
        }
        .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
        .navigationTitle(libraries.atlas.label(drugID))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        // Keep Command-[ consistent with the full-window molecule inspector.
        .navigationBarBackButtonHidden()
        .toolbar {
            if !study.molecule.inspecting || study.topic != .molecule {
                ToolbarItem(placement: .navigation) {
                    Button { dismiss() } label: { Label("Back", systemImage: "chevron.left") }
                        .keyboardShortcut("[", modifiers: .command)
                        .accessibilityIdentifier("study-back")
                }
            }
        }
        #endif
        .studyActions(study)
        .sheet(isPresented: $study.reading) {
            if let root = study.readerPath.first {
                EvidenceReader(atlas: libraries.atlas, initial: root, study: $study)
                    .linkAlerts()
            }
        }
        .onChange(of: study, initial: true) { userLibrary.record(study) }
        .task(id: study.topic) {
            guard study.topic == .molecule, plate == nil else { return }
            let result = await MoleculePlate.load(drugID, from: libraries.molecules)
            guard !Task.isCancelled else { return }
            if case .success(let loaded) = result {
                study.molecule.fingerprint = loaded.molecule.fingerprint
                if loaded.depiction == nil { study.molecule.spatial = true }
            } else {
                // Leave the topic picker available if an optional asset is missing.
                study.molecule.inspecting = false
            }
            plate = result
        }
    }

    private var page: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760 && !typeSize.isAccessibilitySize
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let drug = libraries.atlas.drugs[drugID],
                           let anatomy = libraries.anatomy.entry(for: drugID) {
                            TopicPicker(selection: topic, wide: wide, fullTitle: geometry.size.width >= 960)
                                .id("study-start")
                            content(drug: drug, anatomy: anatomy, wide: wide, scroll: scroll)
                        }
                    }.frame(maxWidth: 1100, alignment: .leading).padding(wide ? 24 : 14).frame(maxWidth: .infinity)
                }
                .task(id: study.topic) {
                    // Wait for the new topic's scroll targets to enter the layout.
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    if study.topic == .anatomy, let anchor = study.siteAnchor {
                        scroll.scrollTo(anchor, anchor: .top)
                    } else if study.topic == .pathway, study.isGuide, let target = study.guideTarget,
                              typeSize.isAccessibilitySize || geometry.size.height < 540 {
                        // At large text sizes the topic picker can fill the screen.
                        scroll.scrollTo("guide-target-" + target, anchor: .top)
                    } else {
                        scroll.scrollTo("study-start", anchor: .top)
                    }
                }
            }
        }
    }

    private var topic: Binding<StudyTopic> {
        Binding(get: { study.topic }, set: { change in
            if change == .kinetics, study.profileID == nil {
                study.selectProfile(libraries.kinetics.profiles(for: drugID).first)
            }
            study.topic = change
        })
    }

    @ViewBuilder
    private func content(drug: Drug, anatomy: DrugAnatomy, wide: Bool, scroll: ScrollViewProxy) -> some View {
        switch study.topic {
        case .anatomy:
            AnatomyStudy(libraries: libraries, drug: drug, anatomy: anatomy, wide: wide,
                         layer: $study.layer, selection: $study.region, targetID: $study.focusedTarget,
                         system: $study.system, closeUp: $study.closeUp,
                         siteAnchor: $study.siteAnchor, scroll: scroll, read: read)
                .onChange(of: study.focusedTarget) {
                    // An explicit map target supersedes a previous pathway focus.
                    guard let target = anatomy.targets.first(where: { $0.id == study.focusedTarget }) else { return }
                    study.branch = nil
                    study.step = libraries.atlas.pathwaySteps(for: drugID)
                        .first { $0.claims.contains { $0.id == target.claimID } }?.id
                    study.isGuide = false
                }
        case .pathway:
            MechanismStudy(libraries: libraries, drug: drug, anatomy: anatomy, study: $study, read: read)
        case .kinetics:
            PharmacokineticsStudy(library: libraries.kinetics, drug: drug, study: $study)
        case .molecule:
            MoleculePanel(record: plate, state: $study.molecule)
        case .evidence:
            EvidenceIndex(libraries: libraries, drug: drug, anatomy: anatomy, study: $study, read: read)
        }
    }

    private func read(_ route: ReaderRoute) {
        study.readerPath = [route]
        study.readerAnchor = nil
        study.sourceURL = nil
        study.reading = true
    }
}

/// Place the student's last selection first when opening this topic. Keep the
/// order fixed while reading so selecting a step doesn't move the controls.
private struct MechanismStudy: View {
    let libraries: StudyLibraries
    let drug: Drug
    let anatomy: DrugAnatomy
    @Binding var study: StudySnapshot
    let read: (ReaderRoute) -> Void
    @State private var guideFirst: Bool

    init(libraries: StudyLibraries, drug: Drug, anatomy: DrugAnatomy, study: Binding<StudySnapshot>,
         read: @escaping (ReaderRoute) -> Void) {
        self.libraries = libraries
        self.drug = drug
        self.anatomy = anatomy
        _study = study
        self.read = read
        _guideFirst = State(initialValue: study.wrappedValue.isGuide)
    }

    var body: some View {
        if guideFirst { GuideStudy(guide: libraries.guide, study: $study) }
        Text(drug.summary).font(.body).fixedSize(horizontal: false, vertical: true)
        let initial = anatomy.targets.first { $0.id == study.focusedTarget }?.claimID
        PathwayStudy(atlas: libraries.atlas, drugID: drug.id, anatomy: anatomy, openRegion: { organ in
            study.region = organ
            study.layer = .humanEffect
            study.closeUp = false
            study.system = nil
            study.siteAnchor = nil
            study.isGuide = false
            study.topic = .anatomy
        }, initialClaim: initial, obscured: study.reading, read: read,
           selected: $study.step, branch: $study.branch, isGuide: $study.isGuide)
        if !guideFirst { GuideStudy(guide: libraries.guide, study: $study) }
    }
}

private struct EvidenceIndex: View {
    let libraries: StudyLibraries
    private var atlas: Atlas { libraries.atlas }
    let drug: Drug
    let anatomy: DrugAnatomy
    @Binding var study: StudySnapshot
    let read: (ReaderRoute) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BookLabel(text: drug.collections.joined(separator: " · ")).foregroundStyle(Color.atlasGreen)
            Text(drug.name).font(.system(.title, design: .serif, weight: .medium))
            if let selection = study.sourceURL,
               let source = anatomy.reviewSources.first(where: { $0.url == selection }) {
                VStack(alignment: .leading, spacing: 6) {
                    BookLabel(text: "Selected source").foregroundStyle(Color.atlasGreen)
                    Link(source.title, destination: source.url).font(.headline)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(14).studyCard()
            }
            if let last = study.readerPath.last {
                Button { study.reading = true } label: {
                    Label("Continue reading · " + title(last), systemImage: "book")
                        .multilineTextAlignment(.leading).frame(minHeight: 44)
                }.buttonStyle(.borderless).accessibilityIdentifier("continue-reader")
            }
            Text(drug.summary)
            if let record = libraries.research.entry(for: drug.id) {
                ResearchDisclosure(record: record, anatomy: anatomy, guide: libraries.guide, drugID: drug.id)
            }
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

    private func title(_ last: ReaderRoute) -> String {
        switch last {
        case .node(let id): return atlas.label(id)
        case .claim(let id):
            guard let claim = atlas.claims[id] else { return "Evidence" }
            return atlas.label(claim.from) + " " + claim.predicate + " " + atlas.label(claim.to)
        }
    }
}
