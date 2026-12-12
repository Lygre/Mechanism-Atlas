import SwiftUI
import AtlasCore

struct PairRoute: Hashable {
    let collection, left, right: String
}

struct InspectorRoute: Hashable {
    let drugID: String
}

struct LibraryView: View {
    let libraries: StudyLibraries
    private var atlas: Atlas { libraries.atlas }
    @State private var path = NavigationPath()
    private struct Browse: Identifiable {
        let id = UUID()
        let collection: String?
    }
    @State private var browse: Browse?
    @State private var showingEdition = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let wide = geometry.size.width >= 680
                ScrollView {
                    VStack(alignment: .leading, spacing: wide ? 28 : 22) {
                        cover(wide: wide)
                        HStack(alignment: .firstTextBaseline) {
                            Text("Collections").font(.title2.weight(.semibold))
                            Spacer()
                            Text("\(atlas.sortedDrugs.count) substances")
                                .font(.subheadline).foregroundStyle(Color.atlasMuted)
                        }
                        LazyVGrid(columns: columns(width: geometry.size.width), spacing: 12) {
                            ForEach(atlas.edition.collections) { section in
                                CollectionCard(section: section, count: section.required.count,
                                               pair: section.featured.map(atlas.label).joined(separator: " & ")) {
                                    path.append(PairRoute(collection: section.name,
                                                          left: section.featured[0], right: section.featured[1]))
                                } browse: {
                                    browse = Browse(collection: section.name)
                                }
                            }
                        }.accessibilityElement(children: .contain).accessibilityLabel("Drug classes")
                    }
                    .accessibilityElement(children: .contain).accessibilityLabel("Study library")
                    .frame(maxWidth: 1120, alignment: .leading)
                    .padding(wide ? 32 : 18).frame(maxWidth: .infinity)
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
                Button { browse = Browse(collection: nil) } label: { Label("Find a substance", systemImage: "magnifyingglass") }
                    .accessibilityIdentifier("library-search")
            }
            .navigationDestination(for: PairRoute.self) { route in
                ComparisonView(libraries: libraries, route: route)
            }
            .navigationDestination(for: InspectorRoute.self) { route in
                DrugInspector(libraries: libraries, drugID: route.drugID) { pair in path.append(pair) }
            }
            .sheet(isPresented: $showingEdition) { EditionView(atlas: atlas) }
            .sheet(item: $browse) { selection in
                SubstancePicker(atlas: atlas, selected: nil, excluded: nil, initialCollection: selection.collection) { drug in
                    path.append(InspectorRoute(drugID: drug.id))
                }
            }
        }
        .tint(.atlasGreen)
        #if os(macOS)
        .frame(minWidth: 540, minHeight: 480)
        #endif
    }

    private func columns(width: CGFloat) -> [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : width >= 950 ? 3 : width >= 380 ? 2 : 1
        return Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count)
    }

    private func cover(wide: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Label("Pharmacology", systemImage: "books.vertical")
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color(red: 0.79, green: 0.87, blue: 0.72))
                Text("Mechanism Atlas").font(.system(wide ? .largeTitle : .title, design: .serif, weight: .medium))
                Text("Explore a molecule, follow its mechanism, and compare its effects across the body.")
                    .font(.body).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                Button { browse = Browse(collection: nil) } label: {
                    Label("Explore a substance", systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.semibold)).padding(.vertical, 6)
                }.buttonStyle(.bordered).tint(.white)
            }
            Spacer(minLength: 0)
            if wide { CoverDiagram().frame(width: 196, height: 125) }
        }
        .foregroundStyle(.white).padding(wide ? 30 : 22).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.atlasCover, in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct CollectionCard: View {
    let section: CollectionGuide
    let count: Int
    let pair: String
    let compare: () -> Void
    let browse: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: compare) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: section.symbol).font(.title3)
                            .frame(width: 36, height: 36).background(section.accent.opacity(0.13), in: Circle())
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.caption).accessibilityHidden(true)
                    }.foregroundStyle(section.accent)
                    Text(section.name).font(.system(.title3, design: .serif, weight: .semibold))
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
                    Text(pair).font(.subheadline).foregroundStyle(Color.atlasMuted).fixedSize(horizontal: false, vertical: true)
                }.contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("\(section.name), compare \(pair)")
            .accessibilityIdentifier("collection-" + section.name)
            Divider()
            Button(action: browse) {
                HStack {
                    Text("Browse all \(count)").font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption)
                }.foregroundStyle(Color.atlasGreen).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Browse all \(count) in \(section.name)")
            .accessibilityIdentifier("browse-" + section.name)
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 144, alignment: .topLeading)
        .background(Color.atlasCard, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasRule))
        .accessibilityElement(children: .contain)
    }
}

struct SubstancePicker: View {
    let atlas: Atlas
    let selected: String?
    let excluded: String?
    let initialCollection: String?
    let choose: (Drug) -> Void
    @State private var query = ""
    @State private var collection: String?
    @Environment(\.dismiss) private var dismiss

    init(atlas: Atlas, selected: String?, excluded: String?, initialCollection: String?, choose: @escaping (Drug) -> Void) {
        self.atlas = atlas; self.selected = selected; self.excluded = excluded
        self.initialCollection = initialCollection; self.choose = choose
        _collection = State(initialValue: initialCollection)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Collection", selection: $collection) {
                    Text("All collections").tag(String?.none)
                    ForEach(atlas.edition.collections) { Text($0.name).tag(Optional($0.name)) }
                }.pickerStyle(.menu).padding(8)
                let entries = atlas.search(query, in: collection).filter { $0.id != excluded }
                if entries.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List(entries) { drug in
                        Button {
                            dismiss()
                            choose(drug)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(drug.name).font(.headline)
                                    Text(drug.role + " · " + drug.collections.joined(separator: ", ")).font(.caption)
                                        .foregroundStyle(.secondary)
                                    if let listing = drug.listing, !listing.atc.isEmpty {
                                        Text(listing.atc.joined(separator: " · ")).font(.caption.monospaced())
                                    }
                                }
                                Spacer()
                                if drug.id == selected { Image(systemName: "checkmark") }
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("choose-" + drug.id)
                    }
                }
            }
            .searchable(text: $query, prompt: "Name, alias, subclass or ATC code")
            .navigationTitle("Choose a substance").toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 440)
        #endif
    }
}
