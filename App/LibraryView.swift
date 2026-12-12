import AtlasCore
import SwiftUI

/// Every study starts with one substance. The origin stays on the back stack
/// with its search term and carries the chosen organ, layer or target forward.
enum StudyOrigin: Hashable {
    case library
    case region(BodyRegion, AnatomyLayer)
    case target(String)
    case guide(String)
}

private enum LibraryRoute: Hashable {
    case systems, targets
    case drugs(collection: String? = nil, origin: StudyOrigin = .library)
    case study(String, StudyOrigin)
}

struct LibraryView: View {
    let libraries: StudyLibraries
    private var atlas: Atlas { libraries.atlas }
    @State private var path = NavigationPath()
    @State private var showingEdition = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let wide = geometry.size.width >= 680 && !typeSize.isAccessibilitySize
                ScrollView {
                    VStack(alignment: .leading, spacing: wide ? 24 : 18) {
                        cover(wide: wide)
                        let layout = wide ? AnyLayout(HStackLayout(spacing: 12)) :
                            AnyLayout(VStackLayout(spacing: 8))
                        layout {
                            entry("Drugs", "Name, alias or ATC code", "pills", .drugs(), "library-search")
                            entry("Body systems", "Organ or tissue", "figure.stand", .systems, "library-systems")
                            entry("Molecular targets", "Receptor, enzyme or gene", "scope", .targets, "library-targets")
                        }
                        HStack(alignment: .firstTextBaseline) {
                            Text("Collections").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                            Spacer()
                            Text("\(atlas.sortedDrugs.count) substances").font(.subheadline).foregroundStyle(Color.atlasMuted)
                        }
                        let count = typeSize.isAccessibilitySize ? 1 : geometry.size.width >= 950 ? 3 : wide ? 2 : 1
                        // All six collections fit in memory. Use a regular grid
                        // so VoiceOver sees each button even outside the viewport.
                        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                            let items = atlas.edition.collections
                            ForEach(Array(stride(from: 0, to: items.count, by: count)), id: \.self) { start in
                                GridRow(alignment: .top) {
                                    ForEach(items[start..<min(start + count, items.count)]) { section in
                                        collection(section)
                                    }
                                }
                            }
                        }
                    }
                    .frame(maxWidth: 1120, alignment: .leading)
                    .padding(wide ? 30 : 16).frame(maxWidth: .infinity)
                }
            }
            .background(Color.atlasPaper).foregroundStyle(Color.atlasInk)
            .navigationTitle("Library")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                Button { showingEdition = true } label: { Label("About this edition", systemImage: "info.circle") }
                    .accessibilityIdentifier("edition-info")
            }
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .systems: RegionDirectory(anatomy: libraries.anatomy) { path.append($0) }
                case .targets: TargetDirectory(anatomy: libraries.anatomy, guide: libraries.guide) { path.append($0) }
                case .drugs(let collection, let origin):
                    DrugDirectory(libraries: libraries, collection: collection, origin: origin) { path.append($0) }
                case .study(let id, let origin):
                    DrugInspector(libraries: libraries, drugID: id, origin: origin)
                }
            }
            .sheet(isPresented: $showingEdition) { EditionView(atlas: atlas) }
        }
        .tint(.atlasGreen)
        #if os(macOS)
        .frame(minWidth: 540, minHeight: 480)
        #endif
    }

    private func cover(wide: Bool) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                BookLabel(text: "Pharmacology  /  \(atlas.edition.version)")
                    .foregroundStyle(Color(red: 0.79, green: 0.87, blue: 0.72))
                Text("Mechanism Atlas").font(.system(wide ? .largeTitle : .title, design: .serif, weight: .medium))
                Text("Explore how a drug acts, where its targets occur and what studies found in people.")
                    .font(.body).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if wide { CoverDiagram().frame(width: 196, height: 116) }
        }
        .foregroundStyle(.white).padding(wide ? 28 : 20).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.atlasCover, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func entry(_ title: String, _ detail: String, _ symbol: String, _ route: LibraryRoute,
                       _ identifier: String) -> some View {
        Button { path.append(route) } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title2).frame(width: 32).foregroundStyle(Color.atlasGreen)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(Color.atlasMuted)
                }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.atlasMuted)
            }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle()).studyCard()
        }.buttonStyle(.plain).accessibilityIdentifier(identifier)
    }

    private func collection(_ section: CollectionGuide) -> some View {
        Button { path.append(LibraryRoute.drugs(collection: section.name)) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: section.symbol).font(.title3)
                        .frame(width: 34, height: 34).background(section.accent.opacity(0.13), in: Circle())
                        .foregroundStyle(section.accent)
                    Text(section.name).font(.system(.title3, design: .serif, weight: .semibold))
                    Spacer()
                    Text(section.required.count.formatted()).font(.subheadline.monospacedDigit())
                        .foregroundStyle(Color.atlasMuted)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.atlasMuted)
                }
                Text(section.question).font(.subheadline).foregroundStyle(Color.atlasMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle()).studyCard()
        }.buttonStyle(.plain).accessibilityLabel("\(section.name), \(section.required.count) substances")
            .accessibilityIdentifier("browse-" + section.name)
    }
}

private struct RegionDirectory: View {
    let anatomy: AnatomyLibrary
    let show: (LibraryRoute) -> Void
    @State private var query = ""
    @State private var layer = AnatomyLayer.humanEffect

    var body: some View {
        let matches = BodyRegion.matching(query)
        List {
            Section {
                Picker("Evidence", selection: $layer) {
                    ForEach([AnatomyLayer.humanEffect, .targetDistribution]) { Text($0.title).tag($0) }
                }.pickerStyle(.menu).accessibilityIdentifier("browse-layer")
                Text(layer == .humanEffect
                     ? "Counts include studies, label reports and case reports. A report alone cannot establish cause."
                     : "These counts describe measured target locations. Tissue expression alone cannot establish a drug effect.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach(BodySystem.allCases) { system in
                let regions = matches.filter { $0.system == system }
                if !regions.isEmpty {
                    Section(system.rawValue) {
                        ForEach(regions) { region in
                            let total = anatomy.drugIDs(region: region, layer: layer).count
                            DirectoryButton(title: region.title, detail: nil, count: total) {
                                show(.drugs(origin: .region(region, layer)))
                            }.accessibilityIdentifier("region-" + region.rawValue)
                        }
                    }
                }
            }
            if matches.isEmpty { ContentUnavailableView.search(text: query) }
        }.navigationTitle("Body systems").studySearch($query, prompt: "Organ, tissue or system")
    }
}

private struct TargetDirectory: View {
    let anatomy: AnatomyLibrary
    let guide: GuideLibrary
    let show: (LibraryRoute) -> Void
    @State private var query = ""

    var body: some View {
        let matches = anatomy.targets(matching: query)
        let assays = guide.targets(matching: query)
        List {
            if !matches.isEmpty {
                Section("Mechanism pathways") {
                    ForEach(matches) { target in
                        let detail = target.role == "Family example" ? "Receptor family" : target.genes.joined(separator: " · ")
                        DirectoryButton(title: target.name, detail: detail, count: anatomy.drugIDs(target: target.id).count) {
                            show(.drugs(origin: .target(target.id)))
                        }.accessibilityIdentifier("target-" + target.id)
                    }
                }
            }
            if !assays.isEmpty {
                Section("Guide to PHARMACOLOGY · Target interactions") {
                    ForEach(assays) { target in
                        DirectoryButton(title: target.name, detail: target.genes.joined(separator: " · "),
                                        count: guide.drugIDs(for: target.id).count) {
                            show(.drugs(origin: .guide(target.id)))
                        }.accessibilityIdentifier("guide-" + target.id)
                    }
                }
            }
            if matches.isEmpty && assays.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .navigationTitle("Molecular targets").studySearch($query, prompt: "Target name or gene symbol")
    }
}

private struct DirectoryButton: View {
    let title: String
    let detail: String?
    var count: Int?
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    if let detail, !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                }.multilineTextAlignment(.leading)
                Spacer()
                if let count {
                    Text(count.formatted()).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        .accessibilityLabel("\(count) substances")
                }
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

private struct DrugDirectory: View {
    let libraries: StudyLibraries
    let collection: String?
    let origin: StudyOrigin
    let show: (LibraryRoute) -> Void
    @State private var query = ""

    private var scope: (title: String, ids: Set<String>?, note: String?) {
        switch origin {
        case .library: (collection ?? "Drugs", nil, nil)
        case .guide(let id):
            (libraries.guide.targets().first { $0.id == id }?.name ?? "Guide interactions",
             libraries.guide.drugIDs(for: id), "Open Mechanism to see the selected interaction. An assay alone cannot establish a clinical effect.")
        case .region(let region, let layer):
            (region.title, libraries.anatomy.drugIDs(region: region, layer: layer), layer.title)
        case .target(let id):
            (libraries.atlas.label(id), libraries.anatomy.drugIDs(target: id),
             libraries.anatomy.targets().first { $0.id == id }?.note)
        }
    }

    var body: some View {
        let filter = scope
        let results = libraries.atlas.search(query, in: collection).filter { filter.ids?.contains($0.id) ?? true }
        List {
            if let note = filter.note, !note.isEmpty { Text(note).font(.callout).foregroundStyle(.secondary) }
            ForEach(results) { drug in
                DirectoryButton(title: drug.name, detail: subtitle(drug)) {
                    show(.study(drug.id, origin))
                }.accessibilityIdentifier("choose-" + drug.id)
            }
            if results.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView("No records in this layer", systemImage: "text.magnifyingglass")
                } else { ContentUnavailableView.search(text: query) }
            }
        }.navigationTitle(filter.title).studySearch($query, prompt: "Name, alias, subclass or ATC code")
    }

    private func subtitle(_ drug: Drug) -> String {
        if case .target(let id) = origin, let link = libraries.anatomy.entry(for: drug.id)?.targets.first(where: { $0.id == id }) {
            let subject = link.via.map { "Via \(libraries.atlas.label($0)) · " } ?? ""
            return subject + link.action + " " + libraries.atlas.label(id)
        }
        return ([drug.listing?.subclass ?? drug.role] + (drug.listing?.atc ?? [])).joined(separator: " · ")
    }
}
