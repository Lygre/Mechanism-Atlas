import AtlasCore
import SwiftUI

/// Read the same bundled decision manifest used by the release checker. Opening
/// an external reference is optional; the inventory and rationale stay offline.
struct EditionView: View {
    let atlas: Atlas
    private let audit: Result<CatalogAudit, Error>
    @Environment(\.dismiss) private var dismiss

    init(atlas: Atlas) {
        self.atlas = atlas
        audit = Result {
            guard let directory = Bundle.main.url(forResource: "Content", withExtension: nil) else {
                throw AtlasError("The bundled content directory is missing.")
            }
            return try CatalogAudit.load(directory: directory, atlas: atlas)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Mechanism Atlas") {
                    let info = Bundle.main.infoDictionary
                    let version = info?["CFBundleShortVersionString"] as? String ?? "—"
                    let build = info?["CFBundleVersion"] as? String ?? "—"
                    LabeledContent("App version", value: "\(version) (\(build))")
                }
                Section("Scientific edition") {
                    LabeledContent("Version", value: atlas.edition.version)
                    LabeledContent("Edition date", value: atlas.edition.date)
                    LabeledContent("Substances", value: atlas.drugs.count.formatted())
                    LabeledContent("Sourced claims", value: atlas.claims.count.formatted())
                }
                Section("Collection coverage") {
                    ForEach(atlas.edition.collections) { group in
                        LabeledContent(group.name, value: group.required.count.formatted())
                    }
                    Text("One ingredient may belong to several collections. The atlas covers international and historical medicines, investigational substances and research probes identified in the sources below. These sources do not constitute an exhaustive register.")
                    Text("A catalog classification establishes membership. We leave unresolved molecular targets unassigned. An experimental finding alone cannot establish approval or clinical benefit.")
                }
                Section("Editorial review") {
                    Text("This edition was curated from published sources using AI assistance. Independent clinical review is pending.")
                    Text("Each connection links to its own observations and sources. Strength labels express an editorial judgment within the stated experimental setting.")
                }
                Section("Reading the visual atlas") {
                    Text("Each molecular model identifies the chemical form and the source of its coordinates. A flexible molecule can adopt many conformations.")
                    Text("Target locations distinguish RNA measurements from protein localization. Observed effects link to human studies, prescribing information, or individual reports. An empty organ entry marks a gap in the sources reviewed for this edition.")
                }
                Section("Guide to PHARMACOLOGY") {
                    Text("The separate interaction file adapts IUPHAR/BPS Guide to PHARMACOLOGY release 2026.4. We matched full InChIKeys and PubChem identifiers, excluded flagged tracers, selected cited rows, formatted target names and actions, and rounded reported log values.")
                    Link("IUPHAR/BPS Guide to PHARMACOLOGY", destination: URL(string: "https://www.guidetopharmacology.org/")!)
                    Link("Interaction data · CC BY-SA 4.0", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!)
                    Link("Database · Open Database License 1.0", destination: URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")!)
                    Link("Guide licensing and attribution", destination: URL(string: "https://www.guidetopharmacology.org/gtopdbAccessPolicy.jsp")!)
                }
                Section("Anatomical illustrations") {
                    Text("Organ images are adapted and repositioned on a schematic figure. A marker represents a region or system, including tissues outside the illustrated section.")
                    Link("Mikael Häggström · Human body diagrams (CC0)", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Female_template_with_organs.svg")!)
                    Link("Wikimedia Commons · Lungs", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Lungs.gif")!)
                    Link("Wikimedia Commons · Kidneys", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Kidneys.gif")!)
                    Link("National Cancer Institute · Skin", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Anatomy_The_Skin_-_NCI_Visuals_Online.jpg")!)
                    Link("NIH BioArt Source · Inner ear, nerve, blood vessels and red blood cell (256, 909, 798, 444)", destination: URL(string: "https://bioart.niaid.nih.gov/")!)
                }
                if let references = atlas.edition.references {
                    Section("Edition references") {
                        Text("The ATC index is maintained by the WHO Collaborating Centre for Drug Statistics Methodology in Oslo, Norway. DrugCentral target annotations and SIDER 4.1 label terms were selected, summarized and grouped for this atlas. These adapted data are shared under CC BY-SA 4.0.")
                        ForEach(references, id: \.url) { source in Link(source.title, destination: source.url) }
                    }
                }
                switch audit {
                case .success(let record):
                    Section("Clinical beta-blocker catalog") {
                        LabeledContent("Catalog edition", value: record.edition)
                        LabeledContent("Reviewed on", value: record.reviewedOn)
                        Text(record.scope)
                        Text(record.method)
                        NavigationLink {
                            CatalogList(audit: record)
                        } label: {
                            Label("Inspect inclusion decisions", systemImage: "list.bullet")
                        }
                        .accessibilityIdentifier("edition-open-decisions")
                    }
                case .failure(let error):
                    Section("Clinical beta-blocker catalog") {
                        Label("Catalog unavailable", systemImage: "exclamationmark.circle")
                        Text(error.localizedDescription).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("About this edition")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 440)
        #endif
    }
}

private struct CatalogList: View {
    let audit: CatalogAudit
    @State private var search = ""

    var body: some View {
        let matches = audit.candidates.filter {
            search.isEmpty || $0.name.localizedStandardContains(search)
                || $0.jurisdiction.localizedStandardContains(search)
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        List {
            if matches.isEmpty {
                ContentUnavailableView.search(text: search)
            } else {
                section("Included in the clinical catalog", entries: matches.filter { $0.disposition == .included })
                section("Excluded from the clinical catalog", entries: matches.filter { $0.disposition == .excluded })
            }
        }
        .searchable(text: $search, prompt: "Substance or jurisdiction")
        .navigationTitle("Catalog decisions")
    }

    @ViewBuilder
    private func section(_ title: String, entries: [CatalogAudit.Candidate]) -> some View {
        if !entries.isEmpty {
            Section("\(title) · \(entries.count)") {
                ForEach(entries) { entry in
                    NavigationLink {
                        List {
                            Section("Decision") {
                                LabeledContent("Status", value: entry.disposition.rawValue)
                                LabeledContent("Jurisdiction", value: entry.jurisdiction)
                                Text(entry.note)
                            }
                            Section("Sources for this decision") {
                                ForEach(entry.sourceIDs, id: \.self) { id in
                                    if let source = audit.sources[id] {
                                        Link(destination: source.url) {
                                            Label(source.title, systemImage: "arrow.up.right.square")
                                        }
                                    }
                                }
                            }
                        }.navigationTitle(entry.name)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.name).font(.headline)
                            Text(entry.jurisdiction).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}
