import Foundation

public enum Outcome: String, Decodable, CaseIterable {
    case therapeutic, physiological, adverse, uncertain

    public var title: String {
        switch self {
        case .therapeutic: "Therapeutic endpoint"
        case .physiological: "Physiological response"
        case .adverse: "Adverse finding"
        case .uncertain: "Uncertain or limited evidence"
        }
    }
}

public enum ExperimentalModel: String, Decodable {
    case assay, animal, isolatedTissue

    public var title: String {
        switch self {
        case .assay: "Laboratory assay"
        case .animal: "Animal model or preparation"
        case .isolatedTissue: "Isolated tissue or cells"
        }
    }
}

public struct Experiment: Identifiable {
    public let id: String
    public let model: ExperimentalModel
    public let claimID: String
    public let evidence: Evidence
    public let source: Source
}

struct EffectMapping: Decodable {
    let region: BodyRegion
    let observations: [Int]
    let outcome: Outcome
}

public struct StudyCitation: Decodable {
    public let source: Source
    public let locator: String

    var valid: Bool {
        !source.title.isEmpty && source.url.scheme == "https" && source.url.host != nil && !locator.isEmpty
    }
}

public struct Physiology: Decodable {
    public let normal, interpretation: String
    public let citation: StudyCitation
}

struct HumanStudy: Decodable {
    let region: BodyRegion
    let title, detail, locator: String
    let source: Source
    let outcome: Outcome
    let kind: AnatomyEvidenceKind

    func site(id: String) throws -> AnatomySite {
        guard [.clinicalStudy, .labelPharmacology, .caseReport].contains(kind),
              StudyCitation(source: source, locator: locator).valid else {
            throw AtlasError("Invalid human study for \(id)")
        }
        return AnatomySite(id: id, region: region, layer: .humanEffect, evidenceKind: kind,
                           title: title, detail: detail, locator: locator, source: source,
                           claimID: nil, outcome: outcome)
    }
}

/// A reviewed explanation can accompany an existing finding. An extra map
/// marker requires an explicit human endpoint, not merely a plausible pathway.
public struct OrganLesson: Decodable {
    public let action, signaling, tissue, interpretation: String
    public let citation: StudyCitation
    let endpoint: String?
    let outcome: Outcome?

    func validate() throws {
        guard citation.valid, [action, signaling, tissue, interpretation].allSatisfy({ !$0.isEmpty }),
              (endpoint == nil) == (outcome == nil) else {
            throw AtlasError("Incomplete organ lesson.")
        }
    }
}
