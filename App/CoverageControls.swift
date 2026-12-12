import AtlasCore
import SwiftUI

/// The list behind this sheet remains the owner of the query and filters, so
/// counts always describe this scope, including a collection or occurrence list.
struct CoverageControls: View {
    let libraries: StudyLibraries
    @Binding var filter: CoverageFilter
    let count: Int?
    @State private var showing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var total: String { count.map(substanceCount) ?? "Updating…" }

    var body: some View {
        // At accessibility sizes the count and button need the full row.
        // Keep both visible, including during a live count update.
        let compact = typeSize.isAccessibilitySize
        let header = compact ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 0) {
            header {
                Button { showing = true } label: {
                    Label("Filters", systemImage: filter.isEmpty ? "line.3.horizontal.decrease.circle" :
                          "line.3.horizontal.decrease.circle.fill")
                        .frame(minHeight: 44)
                }.buttonStyle(.borderless).accessibilityIdentifier("coverage-filters")
                if !compact { Spacer() }
                Text(total).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("scope-total")
            }.frame(maxWidth: .infinity, alignment: .leading)
            if !filter.isEmpty {
                ScrollView(.horizontal) {
                    HStack {
                        clear
                        ForEach(active) { choice in
                            Button(action: choice.toggle) {
                                Label(choice.label, systemImage: "xmark.circle.fill")
                                    .font(.subheadline).padding(.horizontal, 10).frame(minHeight: 44)
                                    .background(Color.atlasGreen.opacity(0.1), in: Capsule())
                            }.buttonStyle(.plain).accessibilityLabel("Remove " + choice.label)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showing) {
            NavigationStack {
                List {
                    Section {
                        ForEach(CoverageRequirement.allCases) { flag in
                            choice(flag, in: $filter.requirements, label: flag.title)
                                .accessibilityIdentifier("filter-" + flag.rawValue)
                        }
                    } header: {
                        Text("Require all selected")
                    } footer: {
                        Text("Filters describe independent records for a substance. A target location alone cannot show an effect in people. Full ADME requires absorption, distribution, metabolism and elimination in one profile.")
                    }
                    Section("Collections · any selected") {
                        ForEach(libraries.atlas.edition.collections) {
                            choice($0.name, in: $filter.collections, label: $0.name)
                        }
                    }
                    Section("Evidence layers · any selected") {
                        ForEach(AnatomyLayer.allCases) { choice($0, in: $filter.layers, label: $0.title) }
                    }
                    Section("Body regions · any selected") {
                        ForEach(BodyRegion.allCases) { choice($0, in: $filter.regions, label: $0.title) }
                    }
                    Section("Molecular targets · any selected") {
                        NavigationLink("Pathway and Guide targets") {
                            TargetChoices(libraries: libraries, filter: $filter)
                        }
                    }
                }.navigationTitle("Coverage filters")
            }
            .safeAreaInset(edge: .bottom) {
                VStack {
                    if compact { filterTotal }
                    HStack {
                        clear.disabled(filter.isEmpty)
                        Spacer()
                        if !compact {
                            filterTotal
                            Spacer()
                        }
                        Button("Done") { showing = false }.keyboardShortcut(.defaultAction)
                            .accessibilityIdentifier("filters-done")
                    }
                }.padding().background(.regularMaterial)
            }
            .linkAlerts()
            #if os(macOS)
            .frame(minWidth: 460, minHeight: 500)
            #endif
        }
    }

    private var filterTotal: some View {
        Text(total).font(.subheadline.monospacedDigit()).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("filter-total")
    }

    private var clear: some View {
        Button("Clear All") { filter = CoverageFilter() }
            .buttonStyle(.borderless).frame(minHeight: 44).accessibilityIdentifier("clear-filters")
    }

    private struct Selection: Identifiable {
        let id: String
        let label: String
        let toggle: () -> Void
    }

    private var active: [Selection] {
        var selections = [Selection]()
        func add<Value: Hashable>(_ value: Value, in values: Binding<Set<Value>>, label: String, id: String) {
            guard values.wrappedValue.contains(value) else { return }
            selections.append(Selection(id: id, label: label) { values.wrappedValue.remove(value) })
        }
        for flag in CoverageRequirement.allCases {
            add(flag, in: $filter.requirements, label: flag.title, id: "flag-" + flag.rawValue)
        }
        for name in filter.collections.sorted() {
            add(name, in: $filter.collections, label: name, id: "collection-" + name)
        }
        for layer in AnatomyLayer.allCases {
            add(layer, in: $filter.layers, label: layer.title, id: "layer-" + layer.rawValue)
        }
        for region in BodyRegion.allCases {
            add(region, in: $filter.regions, label: region.title, id: "region-" + region.rawValue)
        }
        for id in filter.targets.sorted() {
            add(id, in: $filter.targets, label: "Pathway · " + libraries.atlas.label(id), id: "target-" + id)
        }
        for target in libraries.guide.targets() where filter.guideTargets.contains(target.id) {
            add(target.id, in: $filter.guideTargets, label: "Guide · " + target.name, id: "guide-" + target.id)
        }
        return selections
    }
}

private struct TargetChoices: View {
    let libraries: StudyLibraries
    @Binding var filter: CoverageFilter
    @State private var query = ""

    var body: some View {
        List {
            Section("Mechanism pathways") {
                ForEach(libraries.anatomy.targets(matching: query)) { target in
                    let genes = target.role == "Family example" ? [] : target.genes
                    choice(target.id, in: $filter.targets, label: ([target.name] + genes).joined(separator: " · "))
                }
            }
            Section("Guide assays") {
                ForEach(libraries.guide.targets(matching: query)) { target in
                    choice(target.id, in: $filter.guideTargets, label: ([target.name] + target.genes).joined(separator: " · "))
                }
            }
        }.navigationTitle("Molecular targets").studySearch($query, prompt: "Name or gene")
    }
}

private func choice<Value: Hashable>(_ value: Value, in selected: Binding<Set<Value>>, label: String) -> some View {
    Toggle(label, isOn: Binding(get: { selected.wrappedValue.contains(value) }, set: { on in
        if on { selected.wrappedValue.insert(value) }
        else { selected.wrappedValue.remove(value) }
    })).frame(minHeight: 44)
}
