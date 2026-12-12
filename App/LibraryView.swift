import AtlasCore
import SwiftUI

/// Each scene owns the back stack, including the exact scoped result list.
struct LibraryView: View {
    let libraries: StudyLibraries
    let link: IncomingLink?
    private var atlas: Atlas { libraries.atlas }
    @State private var navigation: StudyNavigation
    @Environment(UserLibrary.self) private var library
    @Environment(\.dynamicTypeSize) private var typeSize

    init(libraries: StudyLibraries, link: IncomingLink?) {
        self.libraries = libraries
        self.link = link
        _navigation = State(initialValue: StudyNavigation(resolver: libraries.resolver))
    }

    var body: some View {
        @Bindable var navigation = navigation
        NavigationStack(path: $navigation.path) {
            GeometryReader { geometry in
                let wide = geometry.size.width >= 680 && !typeSize.isAccessibilitySize
                ScrollView {
                    VStack(alignment: .leading, spacing: wide ? 24 : 18) {
                        cover(wide: wide)
                        VStack(spacing: 8) {
                            entry("Search Atlas", "Find a drug, target, finding or source", "magnifyingglass",
                                  .search, "atlas-search")
                                .keyboardShortcut("f", modifiers: .command)
                            savedStudies
                        }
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
                Button { navigation.showingEdition = true } label: { Label("About this edition", systemImage: "info.circle") }
                    .accessibilityIdentifier("edition-info")
            }
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .systems: RegionDirectory(anatomy: libraries.anatomy) { navigation.path.append($0) }
                case .targets: TargetDirectory(anatomy: libraries.anatomy, guide: libraries.guide) { navigation.path.append($0) }
                case .search: AtlasSearchView(libraries: libraries)
                case .favorites: DrugDirectory(libraries: libraries, favoritesOnly: true)
                case .recent: RecentStudies(atlas: atlas)
                case .drugs(let collection, let origin):
                    DrugDirectory(libraries: libraries, collection: collection, origin: origin)
                case .matches(let hit):
                    DrugDirectory(libraries: libraries, hit: hit)
                case .study(let study):
                    DrugInspector(libraries: libraries, initial: study)
                }
            }
            .sheet(isPresented: $navigation.showingEdition) { EditionView(atlas: atlas).linkAlerts() }
        }
        .id(navigation.stackID)
        .linkAlerts()
        .environment(navigation)
        .onChange(of: link, initial: true) { if let link { navigation.receive(link) } }
        .tint(.atlasGreen)
        #if os(macOS)
        .frame(minWidth: 540, minHeight: 480)
        #endif
    }

    private var savedStudies: some View {
        VStack(spacing: 8) {
            if let study = library.recents.first {
                Button { navigation.resume(study) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "book.pages").font(.title2).frame(width: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Continue Studying").font(.headline)
                            Text(atlas.label(study.drugID) + " · " + study.subtitle)
                                .font(.subheadline).foregroundStyle(Color.atlasMuted)
                        }
                        Spacer()
                        Text("Resume").font(.subheadline.bold()).foregroundStyle(Color.atlasGreen)
                    }.padding(14).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).studyCard()
                }.buttonStyle(.plain).accessibilityIdentifier("resume-study")
            }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
            layout {
                Button { navigation.path.append(.favorites) } label: {
                    Label("Favorites", systemImage: "star")
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }.accessibilityIdentifier("library-favorites")
                Button { navigation.path.append(.recent) } label: {
                    Label("Recent Studies", systemImage: "clock.arrow.circlepath")
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }.accessibilityIdentifier("library-history")
            }.buttonStyle(.plain).font(.subheadline.weight(.semibold)).foregroundStyle(Color.atlasGreen)
        }
    }

    private func cover(wide: Bool) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                BookLabel(text: "Scientific edition  /  \(atlas.edition.version)")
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
        Button { navigation.path.append(route) } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title2).frame(minWidth: 32).foregroundStyle(Color.atlasGreen)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(Color.atlasMuted)
                }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.atlasMuted)
                }
            }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle()).studyCard()
        }.buttonStyle(.plain).accessibilityIdentifier(identifier)
    }

    private func collection(_ section: CollectionGuide) -> some View {
        Button { navigation.path.append(LibraryRoute.drugs(collection: section.name)) } label: {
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
                                show(.drugs(origin: .organ(region, layer)))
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
                            show(.drugs(origin: .guide(target: target.id)))
                        }.accessibilityIdentifier("guide-" + target.id)
                    }
                }
            }
            if matches.isEmpty && assays.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .navigationTitle("Molecular targets").studySearch($query, prompt: "Target name or gene symbol")
    }
}

struct DirectoryButton: View {
    let title: String
    let detail: String?
    var count: Int?
    let choose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: choose) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    if let detail, !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                }.multilineTextAlignment(.leading)
                if !typeSize.isAccessibilitySize { Spacer() }
                if let count {
                    Text(typeSize.isAccessibilitySize ? substanceCount(count) : count.formatted())
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        .accessibilityLabel(substanceCount(count))
                }
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }
            }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

private extension StudySnapshot {
    var subtitle: String {
        if reading { return "Evidence" }
        switch topic {
        case .anatomy: return region?.title ?? topic.title
        case .pathway: return isGuide ? "Guide interactions" : topic.title
        case .kinetics:
            if let minutes { return "Pharmacokinetics · " + minutes.formatted() + " min" }
            return topic.title
        default: return topic.title
        }
    }
}

private struct RecentStudies: View {
    let atlas: Atlas
    @Environment(UserLibrary.self) private var library
    @Environment(StudyNavigation.self) private var navigation
    @State private var confirming = false

    var body: some View {
        List {
            ForEach(library.recents, id: \.drugID) { study in
                let name = atlas.label(study.drugID)
                HStack {
                    DirectoryButton(title: name, detail: study.subtitle) { navigation.resume(study) }
                        .accessibilityIdentifier("resume-" + study.drugID)
                    Button { library.removeRecent(study.drugID) } label: {
                        Label("Remove " + name + " from history", systemImage: "minus.circle")
                            .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                    }.buttonStyle(.borderless).accessibilityIdentifier("forget-" + study.drugID)
                }
            }
        }
        .overlay {
            if library.recents.isEmpty {
                ContentUnavailableView("No recent studies", systemImage: "clock",
                                       description: Text("Open a substance to pick up where you left off."))
            }
        }
        .navigationTitle("Recent Studies")
        .toolbar {
            Button("Clear History") { confirming = true }.disabled(library.recents.isEmpty)
                .confirmationDialog("Clear recent studies?", isPresented: $confirming) {
                    Button("Clear History", role: .destructive) { library.clearHistory() }
                } message: { Text("Your favorites will stay saved.") }
        }
    }
}
