import AtlasCore
import SwiftUI

/// Capture every input to an asynchronous search. A replaced task never
/// publishes its rows or counts for the next query.
private struct SearchRequest: Equatable {
    let query: String
    let filter: CoverageFilter
    let favorites: Set<String>
    var kind: AtlasSearchKind? = nil

    init(_ query: String, _ filter: CoverageFilter, _ favorites: Set<String>, kind: AtlasSearchKind? = nil) {
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        self.filter = filter
        self.favorites = favorites
        self.kind = kind
    }
}

private struct HitGroup: Identifiable {
    let id: AtlasSearchKind
    let hits: [AtlasSearchHit]
    let count: Int
}

private struct AtlasResults {
    let request: SearchRequest
    let groups: [HitGroup]
    let count: Int

    /// Group in order of the first ranked hit, retaining rank within a group.
    /// Count a substance once even if a paper or target has many occurrences.
    static func find(_ request: SearchRequest, index: AtlasSearchIndex) async -> Self {
        if request.query.isEmpty {
            let ids = index.drugIDs(filter: request.filter, favorites: request.favorites)
            return Self(request: request, groups: [], count: ids.count)
        }
        let hits = index.search(request.query, filter: request.filter, favorites: request.favorites)
        var seen = Set<AtlasSearchKind>()
        var ids = Set<String>()
        let byKind = Dictionary(grouping: hits, by: \.kind)
        var groups = [HitGroup]()
        for hit in hits where seen.insert(hit.kind).inserted && (request.kind == nil || request.kind == hit.kind) {
            let entries = byKind[hit.kind] ?? []
            let members = Set(entries.flatMap { $0.matches.map(\.drugID) })
            ids.formUnion(members)
            groups.append(HitGroup(id: hit.kind, hits: entries, count: members.count))
        }
        return Self(request: request, groups: groups, count: ids.count)
    }
}

struct AtlasSearchView: View {
    let libraries: StudyLibraries
    @Environment(UserLibrary.self) private var library
    @Environment(StudyNavigation.self) private var navigation
    @State private var query = ""
    @State private var kind: AtlasSearchKind?
    @State private var filter = CoverageFilter()
    @State private var results: AtlasResults?
    @State private var limits: [AtlasSearchKind: Int] = [:]

    var body: some View {
        let favorites: Set<String> = filter.requirements.contains(.favorites) ? library.favorites : []
        let request = SearchRequest(query, filter, favorites, kind: kind)
        let current = results?.request == request ? results : nil
        List {
            CoverageControls(libraries: libraries, filter: $filter, count: current?.count)
            Picker("Show", selection: $kind) {
                Text("All results").tag(AtlasSearchKind?.none)
                ForEach(AtlasSearchKind.allCases) { Text($0.title).tag(Optional($0)) }
            }.pickerStyle(.menu).accessibilityIdentifier("result-scope")
            if let current {
                if request.query.isEmpty {
                    ContentUnavailableView("Search the offline atlas", systemImage: "magnifyingglass",
                        description: Text("Try a drug alias, ADRB1, an organ, an annotated group or words from a finding."))
                } else if current.groups.isEmpty {
                    NoMatches(filtered: !filter.isEmpty, query: query)
                } else {
                    ForEach(current.groups) { group in
                        Section(group.id.title + " · " + substanceCount(group.count)) {
                            let limit = limits[group.id] ?? 40
                            ForEach(group.hits.prefix(limit)) { hit in result(hit) }
                            if group.hits.count > limit {
                                Button("Show more \(group.id.title.lowercased())") { limits[group.id] = limit + 40 }
                            }
                        }
                    }
                }
            } else {
                ProgressView(results == nil ? "Preparing search…" : "Searching…")
            }
        }
        .navigationTitle("Search Atlas")
        .studySearch($query, prompt: "Names, genes, findings or sources")
        .task(id: request) {
            guard results?.request != request else { return }
            if !request.query.isEmpty {
                do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            }
            let index = await libraries.index.value
            guard !Task.isCancelled else { return }
            let response = await AtlasResults.find(request, index: index)
            guard !Task.isCancelled else { return }
            limits = [:]
            results = response
        }
    }

    private func result(_ hit: AtlasSearchHit) -> some View {
        HStack {
            DirectoryButton(title: hit.title, detail: hit.explanation,
                            count: hit.kind.opensDirectory ? hit.drugIDs.count : nil) {
                if hit.kind.opensDirectory {
                    navigation.path.append(.matches(hit))
                } else if let match = hit.matches.first {
                    navigation.open(match.destination)
                }
            }.accessibilityIdentifier("result-" + hit.id)
            if hit.kind == .drug, let match = hit.matches.first {
                FavoriteButton(drugID: match.drugID, name: hit.title)
            }
        }
    }
}

private struct DrugRow: Identifiable {
    let id: String
    let drug: Drug
    let detail: String
    let destination: StudyDestination
}

/// Reuse the same scoped search, star and filter UI for the original
/// directories, Favorites and the second step of a global search.
struct DrugDirectory: View {
    let libraries: StudyLibraries
    var collection: String? = nil
    var origin: StudyLocation = .drug
    var hit: AtlasSearchHit? = nil
    var favoritesOnly = false
    @Environment(UserLibrary.self) private var library
    @Environment(StudyNavigation.self) private var navigation
    @State private var query = ""
    @State private var filter = CoverageFilter()
    @State private var loaded: SearchRequest?
    @State private var rows = [DrugRow]()
    @State private var count = 0
    @State private var visibleRows = 60

    private var title: String {
        if let hit { return hit.title }
        if favoritesOnly { return "Favorites" }
        switch origin {
        case .guide(let id, _): return libraries.guide.targets().first { $0.id == id }?.name ?? "Guide interactions"
        case .organ(let region, _): return region.title
        case .target(let id): return libraries.atlas.label(id)
        default: return collection ?? "Drugs"
        }
    }

    private var note: String? {
        if hit?.kind == .guide { return "An assay alone cannot establish a clinical effect." }
        switch origin {
        case .guide: return "An assay alone cannot establish a clinical effect."
        case .organ(_, let layer): return layer.title
        case .target(let id): return libraries.anatomy.targets().first { $0.id == id }?.note
        default: return hit?.explanation
        }
    }

    var body: some View {
        let favorites: Set<String> = favoritesOnly || filter.requirements.contains(.favorites) ? library.favorites : []
        let request = SearchRequest(query, filter, favorites)
        List {
            CoverageControls(libraries: libraries, filter: $filter, count: loaded == request ? count : nil)
            if let note, !note.isEmpty { Text(note).font(.callout).foregroundStyle(.secondary) }
            if loaded != request {
                ProgressView("Looking up substances…")
            } else if rows.isEmpty {
                if favoritesOnly && favorites.isEmpty {
                    ContentUnavailableView("No favorites yet", systemImage: "star",
                        description: Text("Select the star beside a drug or in its study toolbar."))
                } else {
                    NoMatches(filtered: !filter.isEmpty, query: query)
                }
            } else {
                // Limit the initial accessibility tree for the 990-drug list.
                // Filtering, search and counts always cover the entire scope.
                ForEach(rows.prefix(visibleRows)) { row in
                    HStack {
                        DirectoryButton(title: row.drug.name, detail: row.detail) { navigation.open(row.destination) }
                            .accessibilityIdentifier("choose-" + row.id)
                        FavoriteButton(drugID: row.drug.id, name: row.drug.name)
                    }
                }
                if rows.count > visibleRows {
                    Button("Show more results") { visibleRows += 60 }.frame(minHeight: 44)
                }
            }
        }
        .navigationTitle(title)
        .studySearch($query, prompt: "Name, alias, subclass or ATC code")
        .task(id: request) {
            guard loaded != request else { return }
            let values = await DrugRow.find(request, libraries: libraries, collection: collection,
                                            origin: origin, hit: hit, favoritesOnly: favoritesOnly)
            guard !Task.isCancelled else { return }
            if request.query != loaded?.query || request.filter != loaded?.filter { visibleRows = 60 }
            count = Set(values.map(\.drug.id)).count
            rows = values
            loaded = request
        }
    }

}

private extension DrugRow {
    static func find(_ request: SearchRequest, libraries: StudyLibraries, collection: String?,
                     origin: StudyLocation, hit: AtlasSearchHit?, favoritesOnly: Bool) async -> [DrugRow] {
        let atlas = libraries.atlas
        var scope: Set<String>?
        switch origin {
        case .guide(let id, _): scope = libraries.guide.drugIDs(for: id)
        case .organ(let region, let layer): scope = libraries.anatomy.drugIDs(region: region, layer: layer)
        case .target(let id): scope = libraries.anatomy.drugIDs(target: id)
        default: if favoritesOnly { scope = request.favorites }
        }
        let drugs = atlas.search(request.query, in: collection)
        if let hit {
            let index = await libraries.index.value
            let matches = index.matches(in: hit, filter: request.filter, favorites: request.favorites)
            let byDrug = Dictionary(grouping: matches, by: \.drugID)
            return drugs.flatMap { drug in
                (byDrug[drug.id] ?? []).map { match in
                    let rowID = hit.kind == .source || hit.kind == .group ? match.id : drug.id
                    return DrugRow(id: rowID, drug: drug, detail: match.detail, destination: match.destination)
                }
            }
        }
        // Basic name search remains available while the global index builds.
        if !request.filter.isEmpty {
            let index = await libraries.index.value
            scope = index.drugIDs(filter: request.filter, favorites: request.favorites, scope: scope)
        }
        return drugs.compactMap { drug in
            guard scope?.contains(drug.id) ?? true else { return nil }
            let detail: String
            if case .target(let id) = origin, let link = libraries.anatomy.entry(for: drug.id)?.targets.first(where: {
                $0.id == id && !$0.isExample
            }) {
                let via = link.via.map { "Via \(atlas.label($0)) · " } ?? ""
                detail = via + link.action + " " + atlas.label(id)
            } else {
                detail = ([drug.listing?.subclass ?? drug.role] + (drug.listing?.atc ?? [])).joined(separator: " · ")
            }
            return DrugRow(id: drug.id, drug: drug, detail: detail,
                           destination: StudyDestination(drugID: drug.id, location: origin))
        }
    }
}

func substanceCount(_ count: Int) -> String {
    count.formatted() + (count == 1 ? " substance" : " substances")
}

private struct NoMatches: View {
    let filtered: Bool
    let query: String

    var body: some View {
        if filtered {
            ContentUnavailableView("No matches with these filters", systemImage: "line.3.horizontal.decrease.circle",
                description: Text("Remove a requirement or clear all filters to broaden this search."))
        } else if query.isEmpty {
            ContentUnavailableView("No records in this layer", systemImage: "text.magnifyingglass")
        } else {
            ContentUnavailableView.search(text: query)
        }
    }
}
