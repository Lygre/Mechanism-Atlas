import AtlasCore
import SwiftUI

/// Keep the requested group and assay at the top on entry, without reordering
/// the page under a reader who expands another target or selects a different row.
struct GuideStudy: View {
    let rows: [GuideInteraction]
    @Binding var study: StudySnapshot
    @State private var firstTarget: String?
    @State private var firstRow: Int?

    init(guide: GuideLibrary, study: Binding<StudySnapshot>) {
        let initial = study.wrappedValue
        rows = guide.interactions(for: initial.drugID)
        _study = study
        _firstTarget = State(initialValue: initial.guideTarget)
        _firstRow = State(initialValue: initial.guideRow)
    }

    private var expanded: Binding<Bool> {
        Binding(get: { study.guideExpanded }, set: { value in
            study.guideExpanded = value
            study.isGuide = value && study.guideTarget != nil
        })
    }

    private func expanded(_ id: String, records: [GuideInteraction]) -> Binding<Bool> {
        Binding(get: { study.guideTarget == id }, set: { value in
            study.guideTarget = value ? id : nil
            study.guideRow = value && records.count == 1 ? records.first?.id : nil
            study.isGuide = value
        })
    }

    var body: some View {
        if !rows.isEmpty {
            DisclosureGroup(isExpanded: expanded) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Species identifies the target studied. Activity at a human protein alone cannot establish a response in people.")
                        .font(.callout).foregroundStyle(Color.atlasMuted)
                    groups
                    DisclosureGroup("Reading the measurements") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("pKi and pKd describe binding. pEC50 and pIC50 refer to half-maximal response and inhibition. The prefix p denotes the negative base-10 logarithm of a value in molar units. A higher pEC50 means less compound was needed for half-maximal response in that assay.")
                            Text("pKB and pA2 describe antagonism. A pA2 refers to the antagonist concentration that requires twice the agonist concentration for the same response. Read each value in its experimental context.")
                            Link("Guide to PHARMACOLOGY · Terms and symbols",
                                 destination: URL(string: "https://www.guidetopharmacology.org/pdfs/termsAndSymbols.pdf")!)
                        }.padding(.vertical, 6)
                    }.font(.callout)
                    if let source = rows.first {
                        Link("IUPHAR/BPS Guide to PHARMACOLOGY · Ligand \(source.ligandID)", destination: source.url)
                            .font(.footnote)
                    }
                }.padding(.top, 10)
            } label: {
                Label("Guide interactions (\(rows.count))", systemImage: "scope").font(.headline)
                    .accessibilityIdentifier("guide-interactions")
            }
            .padding(14).studyCard()
        }
    }

    private var groups: some View {
        let grouped = Dictionary(grouping: rows, by: \.targetID)
        let ordered = grouped.keys.sorted { lhs, rhs in
            if lhs == firstTarget || rhs == firstTarget { return lhs == firstTarget && rhs != firstTarget }
            return (grouped[lhs]?.first?.target ?? "", lhs) < (grouped[rhs]?.first?.target ?? "", rhs)
        }
        return ForEach(ordered, id: \.self) { id in
            if let records = grouped[id], let first = records.first {
                Divider()
                DisclosureGroup(isExpanded: expanded(id, records: records)) {
                    VStack(alignment: .leading, spacing: 12) {
                        if records.count > 1 {
                            Text("Select an assay to save your place or share a link to that measurement.")
                                .font(.footnote).foregroundStyle(Color.atlasMuted)
                        }
                        ForEach(records.filter { $0.id == firstRow } + records.filter { $0.id != firstRow }) { row in
                            AssayRow(row: row, selected: study.guideRow == row.id) {
                                study.guideRow = row.id
                                study.isGuide = true
                            }
                        }
                    }.font(.callout).padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(first.target).font(.headline)
                        Text((first.genes + ["\(records.count) " + (records.count == 1 ? "record" : "records")]).joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(Color.atlasMuted)
                    }.accessibilityIdentifier("guide-group-" + id)
                }.id("guide-target-" + id)
            }
        }
    }
}

/// A target can have several species, sites and assay conditions. Keep each
/// Guide row next to its own papers, even if it has no numeric affinity.
private struct AssayRow: View {
    let row: GuideInteraction
    let selected: Bool
    let select: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: select) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(row.action + " · " + row.species).font(.subheadline.bold())
                        if let site = row.site { Text(site) }
                        if let label = row.metric, let value = row.result {
                            Text(label + "  " + value).monospacedDigit()
                        }
                        if let note = row.note { Text(note) }
                        if let assay = row.assay { Text(assay) }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(Color.atlasGreen)
                }
                .multilineTextAlignment(.leading).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityValue(selected ? "Selected" : "")
            .accessibilityHint("Selects this assay for sharing and resuming.")
            .accessibilityIdentifier("guide-row-\(row.id)")
            ForEach(row.references, id: \.self) { pmid in
                Link(destination: URL(string: "https://pubmed.ncbi.nlm.nih.gov/\(pmid)/")!) {
                    Label("PubMed \(pmid)", systemImage: "arrow.up.right.square")
                        .frame(minHeight: 44).contentShape(Rectangle())
                }.accessibilityIdentifier("guide-reference-\(row.id)-\(pmid)")
            }
        }
        .padding(10).background(Color.atlasGreen.opacity(selected ? 0.12 : 0.04), in: RoundedRectangle(cornerRadius: 10))
    }
}
