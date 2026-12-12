import Foundation

/// Broad regions are navigation coordinates. Systemic outcomes such as a symptom score
/// have no anatomical pinpoint. A ventilation measurement belongs to respiratory function
/// even when the drug's molecular site of action is in the central nervous system.
public enum BodyRegion: String, CaseIterable, Codable, Identifiable {
    case brain, eye, ear, heart, vessels, lung, gut, liver, kidney, bladder
    case muscle, skin, endocrine, blood, reproductive, peripheralNerves, systemic

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .brain: return "Brain and spinal cord"
        case .eye: return "Eye"
        case .ear: return "Ear and balance"
        case .heart: return "Heart"
        case .vessels: return "Blood vessels"
        case .lung: return "Respiratory system"
        case .gut: return "Digestive tract"
        case .liver: return "Liver and gallbladder"
        case .kidney: return "Kidney"
        case .bladder: return "Urinary bladder"
        case .muscle: return "Skeletal muscle"
        case .skin: return "Skin"
        case .endocrine: return "Endocrine organs"
        case .blood: return "Blood and immune tissues"
        case .reproductive: return "Reproductive organs"
        case .peripheralNerves: return "Peripheral nerves"
        case .systemic: return "Whole-person findings"
        }
    }
}

public enum AnatomyLayer: String, CaseIterable, Codable, Identifiable {
    case targetDistribution, humanEffect
    public var id: String { rawValue }
    public var title: String { self == .targetDistribution ? "Target locations" : "Human findings" }
}

public enum AnatomyEvidenceKind: String, Decodable {
    case clinicalStudy, labelPharmacology
    case protein, transcript, targetStudy, humanObservation, labelReport, indexedLabel, postmarketingReport, caseReport
    public var title: String {
        switch self {
        case .clinicalStudy: return "Human study"
        case .labelPharmacology: return "Product pharmacology"
        case .protein: return "Human protein staining"
        case .targetStudy: return "Human target-localization study"
        case .transcript: return "Human tissue RNA"
        case .humanObservation: return "Human study or product pharmacology"
        case .labelReport: return "Reported in human labeling"
        case .indexedLabel: return "Historical label term · SIDER 4.1 (2015)"
        case .postmarketingReport: return "Postmarketing report"
        case .caseReport: return "Clinical report or case series"
        }
    }
}

public struct AnatomySite: Identifiable {
    public let id: String
    public let region: BodyRegion
    public let layer: AnatomyLayer
    public let evidenceKind: AnatomyEvidenceKind
    public let title, detail, locator: String
    public let source: Source
    public let claimID: String?
    public var outcome: Outcome? = nil
    public var setting: String? = nil
    /// The parent's conversion and the metabolite's assay are distinct observations.
    public var metaboliteAssay: StudyCitation? = nil
}

public struct OrganSurvey: Identifiable {
    public var id: BodyRegion { region }
    public let region: BodyRegion
    public let sites: [AnatomySite]
}

public struct DrugAnatomy {
    public let targets: [TargetLink]
    public let experiments: [Experiment]
    public let lessons: [BodyRegion: OrganLesson]
    public var hasOnlyIndexedTerms: Bool {
        hasHumanFindings && !sites.contains { $0.layer == .humanEffect && $0.evidenceKind != .indexedLabel }
    }
    public var hasHumanFindings: Bool { sites.contains { $0.layer == .humanEffect } }
    public var initialLayer: AnatomyLayer {
        (hasHumanFindings && !hasOnlyIndexedTerms) || targets.isEmpty ? .humanEffect : .targetDistribution
    }
    public let sites: [AnatomySite]
    /// Focused views need their own claim context, even when a family and
    /// one of its subtypes share the same tissue measurement. Only collapse
    /// repeated measurements in the overview, preferring the specific link.
    public func sites(in layer: AnatomyLayer, focusedOn link: TargetLink? = nil) -> [AnatomySite] {
        if layer == .humanEffect { return sites.filter { $0.layer == .humanEffect } }
        var seen = Set<String>()
        return sites.filter { site in
            guard site.layer == layer else { return false }
            if let link { return site.claimID == link.claimID }
            let key = [site.region.rawValue, site.source.url.absoluteString, site.locator].joined(separator: "\n")
            return seen.insert(key).inserted
        }
    }

    public let survey: [OrganSurvey]
    /// These are the sources used for this edition's maps. A gap states the limits of
    /// this review; it cannot rule out tissue expression or an effect in that organ.
    public let reviewSources: [Source]
}

private struct TargetContext: Decodable {
    let genes: [String]
    let note: String
    /// Family-level studies may have no subtype resolution. A marker for a
    /// representative family member must carry that qualification in its title.
    let role: String?

    func title(_ value: String) -> String {
        role.map { $0 + " · " + value } ?? value
    }

    func metaboliteCitation(_ claim: Claim, conversion: Claim?, atlas: Atlas) -> StudyCitation? {
        guard conversion != nil, let first = claim.evidence.first,
              let source = atlas.sources[first.source] else { return nil }
        return StudyCitation(source: source, locator: first.locator)
    }

    func drugEvidence(claim: Claim, conversion: Claim?, atlas: Atlas) -> String {
        var parts = [String]()
        if let conversion {
            parts.append("\(atlas.label(conversion.from)) \(conversion.predicate) \(atlas.label(conversion.to)).")
        }
        // The studied form can be an isolated enantiomer or a metabolite. Keep
        // the assay's subject and result together, including the species/cell.
        parts.append(claim.scope)
        if let observation = claim.evidence.first {
            parts.append("\(observation.system). \(observation.result)")
        }
        return "Evidence for \(atlas.label(claim.from)) · " + parts.joined(separator: " ")
    }
}

private struct MetaboliteTarget: Decodable {
    let conversion, action: String
}

private struct ReviewedDrug: Decodable {
    let metaboliteTarget: MetaboliteTarget?
    let targetClaims: [String]
    let effectClaims: [String: EffectMapping]
}

private struct AnatomyEdition: Decodable {
    let targets: [String: TargetContext]
    let drugs: [String: ReviewedDrug]
}

private struct LabelReport: Decodable {
    struct Finding: Decodable {
        let region: BodyRegion
        let title, detail: String
        let locator: String?
        let postmarketing: Bool?
    }
    let source: Source
    let locator: String
    let findings: [Finding]
}

private struct ClinicalReport: Decodable {
    let region: BodyRegion
    let title, detail, locator: String
    let source: Source
}

private struct TissueSample: Decodable {
    let region: BodyRegion
    let ensembl, tissue: String
    let nTPM: Double?
    let cell, level, reliability: String?

    func site(gene: String, claim: Claim, context: TargetContext, atlas: Atlas, conversion: Claim?) throws -> AnatomySite {
        guard let url = URL(string: "https://v24.proteinatlas.org/\(ensembl)-\(gene)/tissue"),
              ensembl.hasPrefix("ENSG"), !tissue.isEmpty else {
            throw AtlasError("Invalid Human Protein Atlas tissue identity for \(gene).")
        }
        let kind: AnatomyEvidenceKind
        let measurement: String
        let locator: String
        if let nTPM, nTPM.isFinite, nTPM >= 1, cell == nil, level == nil, reliability == nil {
            kind = .transcript
            let value = nTPM.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(0...1)))
            measurement = "Bulk RNA sequencing measured \(gene) at \(value) nTPM in \(tissue). This measures messenger RNA. Receptor protein abundance, function and drug exposure require separate measurements."
            locator = "Consensus tissue RNA · \(ensembl) · \(tissue)"
        } else if nTPM == nil, let cell, let level, let reliability,
                  ["Enhanced", "Supported"].contains(reliability), ["High", "Medium", "Low"].contains(level) {
            kind = .protein
            measurement = "Human tissue immunohistochemistry showed \(level.lowercased()) \(gene) staining in \(cell) (\(tissue)). The Human Protein Atlas rates the annotation \(reliability.lowercased()). Staining identifies a protein in sampled tissue; the study did not expose it to this drug."
            locator = "Normal tissue immunohistochemistry · \(ensembl) · \(tissue) · \(cell)"
        } else {
            throw AtlasError("Invalid tissue measurement for \(gene) in \(tissue).")
        }
        let detail = [measurement, context.note, context.drugEvidence(claim: claim, conversion: conversion, atlas: atlas)]
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
        return AnatomySite(id: "\(claim.id)/\(gene)/\(region.rawValue)", region: region,
                           layer: .targetDistribution, evidenceKind: kind,
                           title: context.title("\(gene) · \(tissue.capitalized)"), detail: detail, locator: locator,
                           source: Source(title: "Human Protein Atlas v24.1 · \(gene) · \(kind.title)", url: url),
                           claimID: conversion?.id ?? claim.id,
                           metaboliteAssay: context.metaboliteCitation(claim, conversion: conversion, atlas: atlas))
    }
}

public struct AnatomyLibrary {
    private let entries: [String: DrugAnatomy]
    let index: DiscoveryIndex
    private let physiology: [String: Physiology]
    public func physiology(for region: BodyRegion) -> Physiology? { physiology[region.rawValue] }

    /// Drug-to-claim memberships are pinned by the reviewed edition. A shared target's
    /// human tissue distribution can be reused; a human observation cannot be transferred
    /// between two drugs, including stereoisomers, relatives and active metabolites.
    public init(directory: URL, atlas: Atlas) throws {
        func read<T: Decodable>(_ file: String) throws -> T {
            do {
                return try JSONDecoder().decode(T.self, from: Data(contentsOf: directory.appendingPathComponent(file)))
            } catch {
                throw AtlasError("\(file): \(error)")
            }
        }
        physiology = try read("physiology.json")
        guard Set(physiology.keys) == Set(BodyRegion.allCases.map(\.rawValue)),
              physiology.values.allSatisfy({ !$0.normal.isEmpty && !$0.interpretation.isEmpty && $0.citation.valid }) else {
            throw AtlasError("Missing regional physiology or reference.")
        }
        let lessons: [String: [String: OrganLesson]] = try read("organ-lessons.json")
        guard Set(lessons.keys).isSubset(of: atlas.drugs.keys) else {
            throw AtlasError("Organ lesson for unknown ingredient.")
        }
        let studies: [String: [HumanStudy]] = try read("human-studies.json")
        guard Set(studies.keys).isSubset(of: atlas.drugs.keys) else {
            throw AtlasError("Human study for unknown ingredient.")
        }
        let edition: AnatomyEdition = try read("anatomy.json")
        let tissues: [String: [TissueSample]] = try read("human-tissues.json")
        let targetStudies: [String: [ClinicalReport]] = try read("human-target-studies.json")
        let usLabels: [String: LabelReport] = try read("human-labels.json")
        let foreignLabels: [String: LabelReport] = try read("international-labels.json")
        let indexedLabels: [String: LabelReport] = try read("sider-labels.json")
        let regulatory = try usLabels.merging(foreignLabels) { _, _ in
            throw AtlasError("A drug has overlapping regulatory reviews in two label packs.")
        }
        // An index extract must never double-count or replace a reviewed label.
        let labels = try regulatory.merging(indexedLabels) { _, _ in
            throw AtlasError("An indexed label overlaps a regulatory review.")
        }
        let caseReports: [String: [ClinicalReport]] = try read("human-case-reports.json")
        guard Set(targetStudies.keys).isSubset(of: Set(tissues.keys)), Set(labels.keys).union(caseReports.keys).isSubset(of: Set(edition.drugs.keys)) else {
            throw AtlasError("A product label is associated with an unknown drug.")
        }
        var built = [String: DrugAnatomy]()
        for (drugID, review) in edition.drugs {
            guard let drug = atlas.drugs[drugID] else { throw AtlasError("Unknown anatomy drug: \(drugID)") }
            let trace = Dictionary(uniqueKeysWithValues: atlas.trace(drugID).map { ($0.id, $0) })
            var sites = [AnatomySite]()
            var targetClaims: [(claim: Claim, conversion: Claim?)] = try review.targetClaims.map { id in
                guard let claim = trace[id] else { throw AtlasError("Unknown target claim: \(drugID)/\(id)") }
                return (claim, nil)
            }
            if let relation = review.metaboliteTarget {
                guard let conversion = trace[relation.conversion], conversion.from == drugID,
                      let action = atlas.trace(conversion.to).first(where: { $0.id == relation.action }),
                      action.from == conversion.to else { throw AtlasError("Invalid active metabolite link for \(drugID)") }
                targetClaims.append((action, conversion))
            }
            guard targetClaims.isEmpty == (drug.targetGap != nil) else {
                throw AtlasError("Inconsistent target survey for \(drugID)")
            }
            var links = [TargetLink]()
            // Prefer subtype-specific claims over family examples when both describe a gene.
            targetClaims.sort {
                (edition.targets[$0.claim.to]?.genes.count ?? 0) < (edition.targets[$1.claim.to]?.genes.count ?? 0)
            }
            for (claim, conversion) in targetClaims {
                guard claim.stage == .target, let target = edition.targets[claim.to], !target.genes.isEmpty else {
                    throw AtlasError("Unresolved target anatomy: \(drugID)/\(claim.id)")
                }
                let example = claim.pathwayExample == true
                let context = example ? TargetContext(
                    genes: target.genes,
                    note: "This protein illustrates the pathway. The cited evidence does not establish it as the drug’s specific target. " + target.note,
                    role: "Pathway example"
                ) : target
                guard !links.contains(where: { $0.id == claim.to }) else { continue }
                links.append(TargetLink(id: claim.to, claimID: conversion?.id ?? claim.id,
                    via: claim.from == drugID ? nil : claim.from, action: claim.predicate, isExample: example))
                for gene in context.genes {
                    guard let rows = tissues[gene], !rows.isEmpty else { throw AtlasError("Missing tissue survey: \(gene)") }
                    for (index, study) in (targetStudies[gene] ?? []).enumerated() {
                        guard study.source.url.scheme == "https", study.source.url.host != nil else {
                            throw AtlasError("Invalid target-localization source: \(gene)")
                        }
                        let detail = [study.detail, context.note, context.drugEvidence(claim: claim, conversion: conversion, atlas: atlas)]
                            .filter { !$0.isEmpty }.joined(separator: "\n\n")
                        sites.append(AnatomySite(id: "\(claim.id)/\(gene)/study/\(index)", region: study.region,
                            layer: .targetDistribution, evidenceKind: .targetStudy, title: context.title(study.title), detail: detail,
                            locator: study.locator, source: study.source, claimID: conversion?.id ?? claim.id,
                            metaboliteAssay: context.metaboliteCitation(claim, conversion: conversion, atlas: atlas)))
                    }
                    sites += try rows.map { try $0.site(gene: gene, claim: claim, context: context, atlas: atlas, conversion: conversion) }
                }
            }
            // A paper can report both a human and an animal experiment. The manifest
            // assigns individual observations, never an entire paper, to the human map.
            for (id, mapping) in review.effectClaims.sorted(by: { $0.key < $1.key }) {
                guard let claim = trace[id], !mapping.observations.isEmpty else {
                    throw AtlasError("Unresolved human observation: \(drugID)/\(id)")
                }
                for offset in mapping.observations {
                    guard claim.evidence.indices.contains(offset) else { throw AtlasError("Unknown observation in \(id)") }
                    let observation = claim.evidence[offset]
                    guard observation.experiment == nil, let source = atlas.sources[observation.source] else {
                        throw AtlasError("Invalid human evidence in \(id)")
                    }
                    sites.append(AnatomySite(id: "\(id)/\(offset)", region: mapping.region, layer: .humanEffect,
                        evidenceKind: .humanObservation, title: atlas.label(claim.to), detail: observation.result,
                        locator: observation.locator, source: source, claimID: claim.id, outcome: mapping.outcome,
                        setting: [observation.system, observation.measure].joined(separator: "\n")))
                }
            }
            for (index, study) in (studies[drugID] ?? []).enumerated() {
                sites.append(try study.site(id: "\(drugID)/human/\(index)"))
            }
            var organLessons = [BodyRegion: OrganLesson]()
            for (key, lesson) in (lessons[drugID] ?? [:]).sorted(by: { $0.key < $1.key }) {
                guard let region = BodyRegion(rawValue: key) else { throw AtlasError("Unknown organ \(key)") }
                try lesson.validate()
                organLessons[region] = lesson
                if let endpoint = lesson.endpoint, let outcome = lesson.outcome {
                    sites.append(AnatomySite(id: "\(drugID)/lesson/\(key)", region: region, layer: .humanEffect,
                        evidenceKind: .labelPharmacology, title: endpoint, detail: lesson.tissue,
                        locator: lesson.citation.locator, source: lesson.citation.source, claimID: nil, outcome: outcome))
                }
            }
            var experiments = [Experiment]()
            for claim in atlas.trace(drugID) {
                for (i, evidence) in claim.evidence.enumerated() {
                    if let model = evidence.experiment, let source = atlas.sources[evidence.source] {
                        experiments.append(Experiment(id: "\(claim.id)/\(i)", model: model,
                                                      claimID: claim.id, evidence: evidence, source: source))
                    }
                }
            }
            if let label = labels[drugID] {
                guard label.source.url.scheme == "https", label.source.url.host != nil, !label.source.title.isEmpty,
                      !label.locator.isEmpty, !label.findings.isEmpty else {
                    throw AtlasError("Invalid product-label provenance: \(drug.name)")
                }
                for (index, finding) in label.findings.enumerated() {
                    let kind: AnatomyEvidenceKind = indexedLabels[drugID] != nil
                        ? .indexedLabel : (finding.postmarketing == true ? .postmarketingReport : .labelReport)
                    sites.append(AnatomySite(id: "\(drugID)/label/\(index)", region: finding.region,
                                             layer: .humanEffect, evidenceKind: kind, title: finding.title,
                                             detail: finding.detail, locator: finding.locator ?? label.locator, source: label.source,
                                             claimID: nil, outcome: kind == .indexedLabel || kind == .postmarketingReport ? .uncertain : .adverse))
                }
            }
            for (index, report) in (caseReports[drugID] ?? []).enumerated() {
                guard report.source.url.scheme == "https", report.source.url.host != nil,
                      !report.source.title.isEmpty else { throw AtlasError("Invalid report source: \(drugID)") }
                sites.append(AnatomySite(id: "\(drugID)/case/\(index)", region: report.region,
                                         layer: .humanEffect, evidenceKind: .caseReport, title: report.title,
                                         detail: report.detail, locator: report.locator, source: report.source, claimID: nil, outcome: .uncertain))
            }
            let scopedSources = trace.values.flatMap(\.evidence).compactMap { atlas.sources[$0.source] }
            let listingSources = (drug.listing?.sources ?? []).compactMap { atlas.sources[$0] }
            let assaySources = sites.compactMap { $0.metaboliteAssay?.source }
            let localSources = sites.map(\.source) + scopedSources + listingSources + assaySources
            let allSources = (links.isEmpty ? [] : Self.attribution) + localSources + organLessons.values.map(\.citation.source)
            let uniqueSources = Dictionary(grouping: allSources, by: \.url).compactMap { $0.value.first }
            built[drugID] = DrugAnatomy(targets: links, experiments: experiments, lessons: organLessons, sites: sites,
                survey: BodyRegion.allCases.map { region in OrganSurvey(region: region, sites: sites.filter { $0.region == region }) },
                reviewSources: uniqueSources.sorted { $0.title < $1.title })
        }
        entries = built
        let targets = edition.targets.map { id, target in
            StudyTarget(id: id, name: atlas.label(id), note: target.note, genes: target.genes, role: target.role)
        }
        index = DiscoveryIndex(targets: targets, entries: built)
        try validate(drugIDs: Set(atlas.drugs.keys))
    }

    /// Attribution stays with the offline summaries when the original data sources
    /// require connectivity. Each row also links directly to its gene or human study.
    private static let attribution = [
        Source(title: "Human Protein Atlas v24.1 · consensus tissue RNA and protein staining",
               url: URL(string: "https://v24.proteinatlas.org/humanproteome/tissue/data")!),
        Source(title: "Uhlén et al. · Tissue-based map of the human proteome · Science (2015)",
               url: URL(string: "https://doi.org/10.1126/science.1260419")!),
        Source(title: "Human Protein Atlas · CC BY 4.0 · tissue observations selected and grouped by region",
               url: URL(string: "https://www.proteinatlas.org/about/licence")!)
    ]

    public func entry(for drugID: String) -> DrugAnatomy? { entries[drugID] }

    public func validate(drugIDs: Set<String>) throws {
        guard Set(entries.keys) == drugIDs else { throw AtlasError("Anatomy survey does not match the drug roster.") }
        for (id, entry) in entries {
            guard entry.targets.isEmpty == !entry.sites.contains(where: { $0.layer == .targetDistribution }),
                  entry.targets.allSatisfy({ !entry.sites(in: .targetDistribution, focusedOn: $0).isEmpty }),
                  !entry.reviewSources.isEmpty,
                  entry.sites.allSatisfy({ ($0.layer == .humanEffect) == ($0.outcome != nil) }),
                  Set(entry.sites.map(\.id)).count == entry.sites.count,
                  entry.survey.map(\.region) == BodyRegion.allCases,
                  entry.sites.allSatisfy({ !$0.title.isEmpty && !$0.detail.isEmpty && !$0.locator.isEmpty }) else {
                throw AtlasError("Incomplete or duplicate human anatomy findings for \(id).")
            }
        }
    }
}
