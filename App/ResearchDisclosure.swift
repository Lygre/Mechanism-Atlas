import AtlasCore
import SwiftUI

/// A reproducible search can have hundreds of hits but few usable findings.
/// Show the difference, including gaps, without displaying raw abstracts.
struct ResearchDisclosure: View {
    let record: ResearchRecord
    let anatomy: DrugAnatomy
    let guide: GuideLibrary
    let drugID: String

    var body: some View {
        DisclosureGroup("Research coverage") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Evidence in this edition").font(.headline)
                let mapped = anatomy.sites.filter { $0.layer == .humanEffect && $0.evidenceKind != .indexedLabel }
                amount("Human observations and reports", mapped.count)
                let examples = anatomy.targets.filter(\.isExample).count
                amount("Target links", anatomy.targets.count - examples)
                if examples > 0 { amount("Pathway examples", examples) }
                amount("Guide interactions", guide.interactions(for: drugID).count)
                amount("Pharmacokinetic profiles", record.profiles.count)
                if anatomy.hasOnlyIndexedTerms {
                    Text("Historical label terms are displayed separately. They do not count toward the human observations above.")
                }
                Text("Chemical identity").font(.headline)
                Text(record.key).font(.footnote.monospaced()).textSelection(.enabled)
                if let cid = record.cid {
                    Link("PubChem CID \(String(cid))", destination: URL(string: "https://pubchem.ncbi.nlm.nih.gov/compound/\(cid)")!)
                } else {
                    Text("No matching PubChem CID is recorded for this form. The molecule page identifies its source.")
                }
                Text(guide.matched.contains(drugID)
                     ? "Matched by full InChIKey and PubChem CID in Guide release \(guide.version)."
                     : "No two-identifier match in the screened Guide release.")
                Divider()
                Text("Searches · \(record.searches.first?.date ?? "")").font(.headline)
                Text("Automated searches used the drug name and selected aliases. Search results may mention controls, mixtures or related substances. Only selected, attributed findings appear on the map. A gap means this edition has no qualifying entry.")
                    .foregroundStyle(Color.atlasMuted)
                ForEach(record.searches) { query in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(query.kind.title).font(.subheadline.bold())
                        if query.kind == .pubchem {
                            Text("\(query.total) relevant fields in the compound record")
                        } else if query.kind == .fda {
                            Text("\(query.candidates.count) labels sampled · \(query.nameHits) name matches")
                        } else {
                            Text("\(query.total) results · \(query.candidates.count) sampled · \(query.nameHits) name matches")
                        }
                        Link("View \(query.provider) query", destination: query.url)
                    }
                }
            }.font(.callout).padding(.top, 10).frame(maxWidth: .infinity, alignment: .leading)
        }.accessibilityIdentifier("research-coverage")
    }

    private func amount(_ name: String, _ value: Int) -> some View {
        LabeledContent(name, value: value == 0 ? "Gap" : value.formatted())
    }
}
