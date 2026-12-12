import AtlasCore
import SwiftUI

struct AnatomyStudy: View {
    let libraries: StudyLibraries
    let drug: Drug
    let anatomy: DrugAnatomy
    let wide: Bool
    @Binding var layer: AnatomyLayer
    @Binding var selection: BodyRegion?
    @Binding var targetID: String?
    let read: (ReaderRoute) -> Void

    private var focusedLink: TargetLink? { anatomy.targets.first { $0.id == targetID } }
    private var sites: [AnatomySite] {
        let claim = layer == .targetDistribution ? focusedLink?.claimID : nil
        return anatomy.sites.filter { $0.layer == layer && (claim == nil || $0.claimID == claim) }
    }

    var body: some View {
        let region = selection ?? sites.first?.region ?? .systemic
        VStack(alignment: .leading, spacing: 12) {
            if !anatomy.hasHumanFindings {
                Label("No human drug effect is documented for \(drug.name) in this edition.", systemImage: "info.circle")
                    .font(.callout.weight(.semibold)).accessibilityIdentifier("human-gap")
            }
            if let gap = drug.targetGap { Text(gap).font(.callout) }
            Picker("Map layer", selection: $layer) {
                Text("Human findings").tag(AnatomyLayer.humanEffect)
                Text("Target locations").tag(AnatomyLayer.targetDistribution)
            }.pickerStyle(.segmented).accessibilityIdentifier("anatomy-layer")
            if layer == .targetDistribution, let link = focusedLink {
                HStack {
                    Button(libraries.atlas.label(link.id)) { read(.claim(link.claimID)) }
                    Spacer()
                    Button("All targets") { targetID = nil }
                }.accessibilityIdentifier("target-focus")
            }
            Text(layer == .humanEffect
                 ? "Select an organ to read its findings in people."
                 : "The map shows measured protein or RNA. Tissue expression alone cannot establish a drug effect.")
                .font(.callout).foregroundStyle(Color.atlasMuted)
            let columns = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 14)) :
                AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            columns {
                AnatomyFigure(region: region, available: Set(sites.map(\.region)), accent: .atlasGreen) { selection = $0 }
                    .frame(maxWidth: 400).frame(maxWidth: .infinity).padding(10).studyCard()
                findings(region: region)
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
                                let total = sites.filter { $0.region == item }.count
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

    private func findings(region: BodyRegion) -> some View {
        let matching = sites.filter { $0.region == region }
        return VStack(alignment: .leading, spacing: 10) {
            BookLabel(text: layer.title).foregroundStyle(Color.atlasGreen)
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
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).studyCard()
    }
}
