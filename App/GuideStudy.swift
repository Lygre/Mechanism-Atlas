import AtlasCore
import SwiftUI

/// A target can have several species, sites and assay conditions. Keep each
/// Guide row next to its own papers, even if it has no numeric affinity.
struct GuideStudy: View {
    let rows: [GuideInteraction]
    let targetID: String?
    @State private var expanded: Bool

    init(guide: GuideLibrary, drugID: String, targetID: String?) {
        self.rows = guide.interactions(for: drugID)
        self.targetID = targetID
        _expanded = State(initialValue: targetID != nil)
    }

    var body: some View {
        if !rows.isEmpty {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Species identifies the target studied. Activity at a human protein alone cannot establish a response in people.")
                        .font(.callout).foregroundStyle(Color.atlasMuted)
                    DisclosureGroup("Reading the measurements") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("pKi and pKd describe binding. pEC50 and pIC50 refer to half-maximal response and inhibition. The prefix p denotes the negative base-10 logarithm of a value in molar units. A higher pEC50 means less compound was needed for half-maximal response in that assay.")
                            Text("pKB and pA2 describe antagonism. A pA2 refers to the antagonist concentration that requires twice the agonist concentration for the same response. Read each value in its experimental context.")
                            Link("Guide to PHARMACOLOGY · Terms and symbols",
                                 destination: URL(string: "https://www.guidetopharmacology.org/pdfs/termsAndSymbols.pdf")!)
                        }.padding(.vertical, 6)
                    }.font(.callout)
                    let groups = Dictionary(grouping: rows, by: \.targetID)
                    ForEach(groups.keys.sorted { lhs, rhs in
                        if lhs == targetID || rhs == targetID { return lhs == targetID && rhs != targetID }
                        return (groups[lhs]?.first?.target ?? "") < (groups[rhs]?.first?.target ?? "")
                    }, id: \.self) { id in
                        if let records = groups[id], let first = records.first {
                            Divider()
                            GuideTargetRows(first: first, rows: records, focused: id == targetID)
                        }
                    }
                    if let source = rows.first {
                        Link("IUPHAR/BPS Guide to PHARMACOLOGY · Ligand \(source.ligandID)", destination: source.url)
                            .font(.footnote)
                    }
                }.padding(.top, 10)
            } label: {
                Label("Guide interactions (\(rows.count))", systemImage: "scope").font(.headline)
            }
            .padding(14).studyCard().accessibilityIdentifier("guide-interactions")
        }
    }
}

private struct GuideTargetRows: View {
    let first: GuideInteraction
    let rows: [GuideInteraction]
    @State var focused: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $focused) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(row.action + " · " + row.species).font(.subheadline.bold())
                        if let site = row.site { Text(site) }
                        if let label = row.metric, let value = row.result {
                            Text(label + "  " + value).monospacedDigit()
                        }
                        if let note = row.note { Text(note) }
                        if let assay = row.assay { Text(assay) }
                        ForEach(row.references, id: \.self) { pmid in
                            Link("PubMed \(pmid)", destination: URL(string: "https://pubmed.ncbi.nlm.nih.gov/\(pmid)/")!)
                        }
                    }
                }
            }.font(.callout).padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(first.target).font(.headline)
                Text((first.genes + ["\(rows.count) " + (rows.count == 1 ? "record" : "records")]).joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(Color.atlasMuted)
            }
        }
    }
}
