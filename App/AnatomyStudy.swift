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
    @Binding var system: BodySystem?
    @Binding var closeUp: Bool
    @Binding var siteAnchor: String?
    let scroll: ScrollViewProxy
    let read: (ReaderRoute) -> Void

    @State private var search = ""
    @State private var contextVisibility = [String: Bool]()
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var focusedLink: TargetLink? { anatomy.targets.first { $0.id == targetID } }
    private var sites: [AnatomySite] {
        anatomy.sites(in: layer, focusedOn: focusedLink)
    }

    private var region: BodyRegion {
        if let selection { return selection }
        let candidates = sites.filter { system == nil || $0.region.system == system }
        return candidates.first { $0.outcome == .therapeutic }?.region ?? candidates.first?.region
            ?? system?.regions.first ?? .systemic
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !anatomy.hasHumanFindings || anatomy.hasOnlyIndexedTerms {
                Label(anatomy.hasOnlyIndexedTerms
                      ? "Only historical label terms are indexed for \(drug.name). No direct human finding is documented here."
                      : "No human drug effect is documented for \(drug.name) in this edition.", systemImage: "info.circle")
                    .font(.callout.weight(.semibold)).accessibilityIdentifier("human-gap")
            }
            if let gap = drug.targetGap { Text(gap).font(.callout) }
            if layer == .targetDistribution, (focusedLink.map { [$0] } ?? anatomy.targets).contains(where: \.isExample) {
                Text("Pathway examples show where a representative protein was measured. Its role as a specific target of this drug is unresolved.")
                    .font(.callout.weight(.medium))
            }
            let controls = wide ? AnyLayout(HStackLayout(spacing: 16)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            controls {
                if typeSize.isAccessibilitySize { layerPicker.pickerStyle(.menu) }
                else { layerPicker.pickerStyle(.segmented).frame(maxWidth: 440) }
                if layer == .targetDistribution, !anatomy.targets.isEmpty { targetMenu }
            }
            Text(layer == .humanEffect
                 ? "Select an organ to read findings in people. A reported event alone cannot establish cause."
                 : "The map shows measured protein or RNA. Tissue expression alone cannot establish a drug effect.")
                .font(.callout).foregroundStyle(Color.atlasMuted)
            let columns = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) :
                AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            columns {
                VStack(spacing: 6) {
                    figureTools
                    if !wide {
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                scroll.scrollTo("organ-detail", anchor: .top)
                            }
                        } label: {
                            Label("Read about \(region.title.lowercased())", systemImage: "arrow.down.circle")
                                .font(.callout.weight(.medium)).frame(minHeight: 36)
                        }.buttonStyle(.borderless).accessibilityIdentifier("organ-read")
                    }
                    if closeUp && region != .systemic {
                        OrganCloseUp(region: region)
                    } else {
                        AnatomyFigure(region: region, available: Set(sites.map(\.region)), system: system) { select($0) }
                            .frame(maxWidth: 418)
                    }
                    if typeSize.isAccessibilitySize {
                        regionList
                    } else {
                        DisclosureGroup("Find an organ") { regionList }.font(.callout).padding(6)
                    }
                }.padding(10).frame(maxWidth: wide ? 430 : .infinity).studyCard()
                VStack(alignment: .leading, spacing: 12) {
                    if !wide {
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                scroll.scrollTo("study-start", anchor: .top)
                            }
                        } label: {
                            Label("Return to map", systemImage: "arrow.up.circle").frame(minHeight: 44)
                        }.buttonStyle(.borderless).accessibilityIdentifier("return-map")
                    }
                    findings
                    if !anatomy.experiments.isEmpty { experiments }
                }.frame(maxWidth: .infinity, alignment: .leading).id("organ-detail")
            }
        }
        .onChange(of: layer) { siteAnchor = nil }
        .onChange(of: selection) { siteAnchor = nil }
        .onChange(of: targetID) { siteAnchor = nil }
    }

    private var layerPicker: some View {
        Picker("Map layer", selection: $layer) {
            Text("Human findings").tag(AnatomyLayer.humanEffect)
            Text("Target locations").tag(AnatomyLayer.targetDistribution)
        }.accessibilityIdentifier("anatomy-layer")
    }

    private func targetLabel(_ link: TargetLink) -> String {
        let name = libraries.atlas.label(link.id)
        return link.isExample ? name + " · Pathway example" : name
    }

    private var targetMenu: some View {
        Menu {
            Button("All targets") { targetID = nil }
            ForEach(anatomy.targets) { link in
                Button(targetLabel(link)) {
                    targetID = link.id
                    selection = nil
                    closeUp = false
                }
            }
        } label: {
            Label(focusedLink.map(targetLabel) ?? "All targets", systemImage: "scope")
                .multilineTextAlignment(.leading)
        }.accessibilityIdentifier("target-focus")
    }

    private var figureTools: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Menu {
                Button("All systems") { system = nil }
                ForEach(BodySystem.allCases) { item in
                    Button(item.rawValue) {
                        system = item
                        selection = nil
                        closeUp = false
                    }
                }
            } label: {
                Label(system?.rawValue ?? "All systems", systemImage: "square.3.layers.3d")
            }.accessibilityIdentifier("system-filter")
            Spacer(minLength: 2)
            if region != .systemic {
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                        selection = region
                        closeUp.toggle()
                    }
                } label: {
                    Label(closeUp ? "Body map" : "Focus", systemImage: closeUp ? "figure.stand" : "viewfinder")
                        .frame(minHeight: 44).padding(.horizontal, 6).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("organ-focus")
            }
        }.font(.subheadline.weight(.medium))
    }

    private func select(_ item: BodyRegion) {
        if system != nil && item.system != system { system = nil }
        if item == .systemic { closeUp = false }
        selection = item
    }

    private var regionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("Search organs and systems", text: $search).textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("organ-search").padding(.vertical, 8)
            let matches = BodyRegion.matching(search)
            if matches.isEmpty { Text("No matching organ").font(.callout) }
            ForEach(matches) { item in
                Button { select(item) } label: {
                    HStack {
                        Text(item.title).multilineTextAlignment(.leading)
                        Spacer()
                        Text(sites.filter { $0.region == item }.count.formatted()).foregroundStyle(Color.atlasMuted)
                        if item == region { Image(systemName: "checkmark") }
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(region == item ? .isSelected : [])
                    .accessibilityIdentifier("system-" + item.rawValue)
                Divider()
            }
        }
    }

    private var findings: some View {
        let matching = sites.filter { $0.region == region }
        return VStack(alignment: .leading, spacing: 12) {
            BookLabel(text: layer.title).foregroundStyle(Color.atlasGreen)
            Text(region.title).font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("organ-heading")
            if let physiology = libraries.anatomy.physiology(for: region) {
                Text(physiology.normal).font(.callout)
                DisclosureGroup("How to read the evidence") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(physiology.interpretation)
                        citation(physiology.citation)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                }.font(.callout)
            }
            if layer == .humanEffect, let lesson = anatomy.lessons[region] {
                Divider()
                Text("How \(drug.name) acts").font(.headline)
                teachingStep("Drug action", lesson.action)
                teachingStep("Signaling", lesson.signaling)
                teachingStep("Tissue response", lesson.tissue)
                teachingStep("Clinical relevance", lesson.interpretation)
                citation(lesson.citation)
            }
            if matching.isEmpty {
                Text(layer == .humanEffect ? "No human finding is mapped to this region in this edition."
                     : "No measured target location is mapped to this region for the current selection.")
                    .font(.callout).foregroundStyle(Color.atlasMuted)
            } else if layer == .humanEffect {
                ForEach(Outcome.allCases, id: \.self) { outcome in
                    let findings = matching.filter { $0.outcome == outcome }
                    if !findings.isEmpty {
                        Divider()
                        Text(outcome.title).font(.headline).foregroundStyle(outcome == .adverse ? Color("Copper") : .atlasGreen)
                        ForEach(findings) { site in finding(site) }
                    }
                }
            } else {
                ForEach(matching) { site in Divider(); finding(site) }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studyCard().id(region.id + layer.id)
    }

    private func teachingStep(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Color.atlasMuted)
            Text(detail).font(.callout)
        }.accessibilityElement(children: .combine)
    }

    private func citation(_ item: StudyCitation) -> some View {
        Link(item.source.title + " · " + item.locator, destination: item.source.url)
            .font(.footnote.weight(.medium)).multilineTextAlignment(.leading)
    }

    private func finding(_ site: AnatomySite) -> some View {
        let focused = siteAnchor != nil && site.readerAnchor == siteAnchor
        let context = Binding(get: { contextVisibility[site.id] ?? focused },
                              set: { contextVisibility[site.id] = $0 })
        return VStack(alignment: .leading, spacing: 6) {
            if focused {
                Button {
                    scroll.scrollTo("study-start", anchor: .top)
                } label: {
                    Label("Return to map", systemImage: "arrow.up.circle").frame(minHeight: 44)
                }.buttonStyle(.borderless).accessibilityIdentifier("return-site-map")
            }
            BookLabel(text: site.evidenceKind.title).foregroundStyle(Color.atlasMuted)
            Text(site.title).font(.body.weight(.semibold))
            if !site.id.contains("/lesson/") { Text(site.detail).font(.callout) }
            DisclosureGroup("Study context and source", isExpanded: context) {
                VStack(alignment: .leading, spacing: 9) {
                    if let setting = site.setting { Text(setting) }
                    if let assay = site.metaboliteAssay {
                        Text("Active metabolite assay").font(.subheadline.bold())
                        citation(assay)
                    }
                    if let claim = site.claimID {
                        Button { read(.claim(claim)) } label: {
                            Label(site.metaboliteAssay == nil ? "Inspect evidence" : "Inspect parent drug conversion",
                                  systemImage: "text.magnifyingglass")
                        }
                    }
                    Text(site.locator).foregroundStyle(Color.atlasMuted)
                    Link(destination: site.source.url) {
                        Label(site.source.title, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading)
                    }
                }.font(.footnote).padding(.top, 6).frame(maxWidth: .infinity, alignment: .leading)
            }.font(.callout)
        }
        .padding(focused ? 10 : 0).padding(.vertical, 4)
        .background(Color.atlasGreen.opacity(focused ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 10))
        .id(focused ? site.readerAnchor : site.id)
    }

    private var experiments: some View {
        DisclosureGroup("Experimental findings · \(anatomy.experiments.count)") {
            VStack(alignment: .leading, spacing: 10) {
                Text("These experiments belong to the drug study as a whole. They cannot demonstrate a response in people.")
                    .foregroundStyle(Color.atlasMuted)
                ForEach(anatomy.experiments) { experiment in
                    Divider()
                    BookLabel(text: experiment.model.title).foregroundStyle(Color.atlasGreen)
                    Text(experiment.evidence.system).font(.callout.weight(.medium))
                    Text(experiment.evidence.result)
                    Button("Inspect experiment") { read(.claim(experiment.claimID)) }
                }
            }.font(.callout).padding(.top, 10).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(16).studyCard().accessibilityIdentifier("experimental-findings")
    }
}

private struct OrganCloseUp: View {
    let region: BodyRegion
    private var plate: (String, String) {
        switch region {
        case .brain: ("brain", "Coronal section through the cerebral hemispheres")
        case .eye: ("eye", "Eye in section with the iris, lens, retina and optic nerve")
        case .ear: ("ear", "Inner ear with cochlea and semicircular canals")
        case .heart: ("heart", "Heart and great vessels")
        case .vessels: ("vessels", "Branches of the microcirculation")
        case .lung: ("lung", "Trachea and bronchial tree")
        case .gut: ("gut", "Small and large intestines")
        case .liver: ("liver", "Liver in anterior view")
        case .kidney: ("kidney", "Paired kidneys and proximal ureters")
        case .bladder: ("urinary", "Ureters draining into the urinary bladder")
        case .muscle: ("muscle", "Skeletal muscle of the thigh")
        case .skin: ("skin", "Skin, glands and vessels in section")
        case .endocrine: ("thyroid", "Thyroid gland, one example of endocrine tissue")
        case .blood: ("blood", "Red blood cell, one component of blood")
        case .reproductive: ("pelvis", "Uterus, uterine tubes and ovaries")
        case .peripheralNerves: ("nerve", "Branching peripheral nerve fibers")
        case .systemic: ("", "")
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(region.title).font(.headline)
            Image("organ-" + plate.0).resizable().scaledToFit().frame(maxHeight: 300)
                .padding(14).background(.white, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            Text(plate.1).font(.callout).foregroundStyle(Color.atlasMuted)
            Text("Illustrative anatomy · not to scale").font(.caption).foregroundStyle(Color.atlasMuted)
        }.padding(.vertical, 14).accessibilityElement(children: .combine).accessibilityIdentifier("organ-closeup")
    }
}
