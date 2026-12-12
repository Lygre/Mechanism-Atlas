import AtlasCore
import SwiftUI

/// Both body figures bind to one selection. The findings themselves are queried
/// per substance so a location or source on one side never migrates to its peer.
struct AnatomyStudy: View {
    let libraries: StudyLibraries
    let drugIDs: [String]
    let wide: Bool
    let read: (ReaderRoute) -> Void
    @State private var layer: AnatomyLayer
    @State private var selection: BodyRegion?

    init(libraries: StudyLibraries, drugIDs: [String], wide: Bool, read: @escaping (ReaderRoute) -> Void) {
        self.libraries = libraries
        self.drugIDs = drugIDs
        self.wide = wide
        self.read = read
        // A research probe can have clear human tissue expression data but no
        // documented human drug response. Open the layer that has findings.
        let hasHumanEffects = drugIDs.contains { id in
            libraries.anatomy.entry(for: id)?.sites.contains { $0.layer == .humanEffect } == true
        }
        _layer = State(initialValue: hasHumanEffects ? .humanEffect : .targetDistribution)
    }

    private func sites(for id: String) -> [AnatomySite] {
        libraries.anatomy.entry(for: id)?.sites.filter { $0.layer == layer } ?? []
    }

    var body: some View {
        let region = selection ?? drugIDs.lazy.compactMap { sites(for: $0).first?.region }.first ?? .brain
        VStack(alignment: .leading, spacing: 14) {
            Text("Anatomy & effects").font(.system(.title2, design: .serif, weight: .semibold))
            Picker("Map layer", selection: $layer) {
                Text("Observed effects").tag(AnatomyLayer.humanEffect)
                Text("Target locations").tag(AnatomyLayer.targetDistribution)
            }.pickerStyle(.segmented).accessibilityIdentifier("anatomy-layer")
            Text(layer == .humanEffect
                 ? "Dots mark systems with documented human findings. Select a system to read the evidence."
                 : "Dots mark systems with measurements of target protein or its RNA. Select a system to inspect the human tissue evidence.")
                .font(.callout).foregroundStyle(Color.atlasMuted)
            let columns = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            columns {
                ForEach(drugIDs, id: \.self) { id in
                    let accent = id == drugIDs.first ? Color.atlasGreen : Color("Copper")
                    VStack(alignment: .leading, spacing: 4) {
                        BookLabel(text: libraries.atlas.label(id)).foregroundStyle(accent)
                        if layer == .targetDistribution, libraries.anatomy.entry(for: id)?.comparisonOnly == true {
                            Text("Class example only. This map shows a reference target. Binding by this ingredient remains unconfirmed here.")
                                .font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                        }
                        AnatomyFigure(region: region, available: Set(sites(for: id).map(\.region)), accent: accent) { selection = $0 }
                            .frame(maxWidth: 400).frame(maxWidth: .infinity)
                    }.padding(10).studyCard()
                }
            }
            HStack {
                Text("Organ system").font(.headline)
                Spacer()
                Picker("Organ system", selection: Binding(get: { region }, set: { selection = $0 })) {
                    ForEach(BodyRegion.allCases) { item in Text(item.title).tag(item) }
                }.labelsHidden().pickerStyle(.menu).accessibilityIdentifier("organ-select")
            }
            columns {
                ForEach(drugIDs, id: \.self) { id in
                    findings(for: id, region: region)
                }
            }
            DisclosureGroup("All organ systems") {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(BodyRegion.allCases) { item in
                        Button {
                            selection = item
                        } label: {
                            HStack {
                                Text(item.title)
                                Spacer()
                                let total = drugIDs.reduce(0) { $0 + sites(for: $1).filter { $0.region == item }.count }
                                Text(total.formatted()).foregroundStyle(Color.atlasMuted)
                                if item == region { Image(systemName: "checkmark") }
                            }.frame(minHeight: 40).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(item.title).accessibilityAddTraits(region == item ? .isSelected : [])
                            .accessibilityIdentifier("system-" + item.rawValue)
                        Divider()
                    }
                }
            }.padding(12).studyCard()
        }
    }

    private func findings(for id: String, region: BodyRegion) -> some View {
        let matching = sites(for: id).filter { $0.region == region }
        return VStack(alignment: .leading, spacing: 10) {
            BookLabel(text: libraries.atlas.label(id)).foregroundStyle(id == drugIDs.first ? Color.atlasGreen : Color("Copper"))
            Text(region.title).font(.title3.weight(.semibold))
            if matching.isEmpty {
                Text(layer == .humanEffect ? "No human finding identified in this edition for this system." : "No target location mapped in this edition for this system.")
                    .font(.callout).foregroundStyle(Color.atlasMuted)
            }
            ForEach(matching) { site in
                Divider()
                BookLabel(text: site.evidenceKind.title).foregroundStyle(Color.atlasMuted)
                Text(site.title).font(.headline)
                Text(site.detail).font(.callout)
                Text(site.locator).font(.footnote).foregroundStyle(Color.atlasMuted)
                if let claim = site.claimID {
                    Button { read(.claim(claim)) } label: { Label("Inspect study finding", systemImage: "text.magnifyingglass") }
                }
                Link(destination: site.source.url) {
                    Label(site.source.title, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading)
                }.font(.footnote.weight(.semibold))
            }
            if let sources = libraries.anatomy.entry(for: id)?.reviewSources, !sources.isEmpty {
                Divider()
                DisclosureGroup("Sources reviewed") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(sources.enumerated()), id: \.offset) { _, source in
                            Link(source.title, destination: source.url).multilineTextAlignment(.leading)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 5)
                }.font(.footnote)
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).studyCard()
    }
}

private extension View {
    func studyCard() -> some View {
        background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
    }
}
