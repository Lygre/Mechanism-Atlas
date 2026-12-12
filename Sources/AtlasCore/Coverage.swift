import Foundation

/// Requirements describe the breadth of a drug's records. A conjunction is
/// never evidence that the selected organ, target and study are causally related.
public enum CoverageRequirement: String, CaseIterable, Identifiable {
    case guide, organLesson, humanFindings, kinetics, fullADME, measuredSamples, challenged, favorites

    public var id: Self { self }
    public var title: String {
        switch self {
        case .guide: "Guide interactions"
        case .organLesson: "Organ lesson"
        case .humanFindings: "Human findings beyond indexed terms"
        case .kinetics: "Any pharmacokinetic profile"
        case .fullADME: "Full ADME in one profile"
        case .measuredSamples: "Measured concentration samples"
        case .challenged: "Challenged claims"
        case .favorites: "Favorites only"
        }
    }
}

public struct CoverageFilter: Hashable {
    public var collections = Set<String>()
    public var regions = Set<BodyRegion>()
    public var layers = Set<AnatomyLayer>()
    public var targets = Set<String>()
    public var guideTargets = Set<String>()
    public var requirements = Set<CoverageRequirement>()

    public init() {}
    public var isEmpty: Bool { self == Self() }
}

extension KineticProfile {
    /// Do not pool phases across routes, formulations or source studies.
    var hasFullADME: Bool {
        Set(findings.map(\.phase)).isSuperset(of: [.absorption, .distribution, .metabolism, .elimination])
    }
}

/// Precompute membership once from the same validated records used by the
/// release audit. Favorites enter only at query time, including in other windows.
struct CoverageIndex {
    private let all: Set<String>
    private var requirements = [CoverageRequirement: Set<String>]()
    private var collections = [String: Set<String>]()
    private var targets = [String: Set<String>]()
    private var guideTargets = [String: Set<String>]()
    private var regions = [BodyRegion: [AnatomyLayer: Set<String>]]()

    init(atlas: Atlas, anatomy: AnatomyLibrary, guide: GuideLibrary, kinetics: PharmacokineticsLibrary) {
        all = Set(atlas.drugs.keys)
        for target in anatomy.targets() { targets[target.id] = anatomy.drugIDs(target: target.id) }
        for target in guide.targets() { guideTargets[target.id] = guide.drugIDs(for: target.id) }
        for region in BodyRegion.allCases {
            for layer in AnatomyLayer.allCases {
                regions[region, default: [:]][layer] = anatomy.drugIDs(region: region, layer: layer)
            }
        }
        for (id, drug) in atlas.drugs {
            for name in drug.collections { collections[name, default: []].insert(id) }
            guard let entry = anatomy.entry(for: id) else { continue }
            let profiles = kinetics.profiles(for: id)
            if !guide.interactions(for: id).isEmpty { requirements[.guide, default: []].insert(id) }
            if !entry.lessons.isEmpty { requirements[.organLesson, default: []].insert(id) }
            if entry.hasHumanFindings && !entry.hasOnlyIndexedTerms {
                requirements[.humanFindings, default: []].insert(id)
            }
            if !profiles.isEmpty { requirements[.kinetics, default: []].insert(id) }
            if profiles.contains(where: \.hasFullADME) { requirements[.fullADME, default: []].insert(id) }
            if profiles.contains(where: { $0.series != nil }) { requirements[.measuredSamples, default: []].insert(id) }
            if atlas.trace(id).contains(where: \.hasChallenge) { requirements[.challenged, default: []].insert(id) }
        }
    }

    func drugIDs(filter: CoverageFilter, favorites: Set<String>, scope: Set<String>?) -> Set<String> {
        var result = scope.map(all.intersection) ?? all
        for flag in filter.requirements {
            result.formIntersection(flag == .favorites ? favorites : (requirements[flag] ?? []))
        }
        if !filter.collections.isEmpty {
            result.formIntersection(filter.collections.flatMap { collections[$0] ?? [] })
        }
        if !filter.targets.isEmpty || !filter.guideTargets.isEmpty {
            let pathways = filter.targets.flatMap { targets[$0] ?? [] }
            let assays = filter.guideTargets.flatMap { guideTargets[$0] ?? [] }
            result.formIntersection(pathways + assays)
        }
        if !filter.regions.isEmpty || !filter.layers.isEmpty {
            // A target measurement in the heart and a human finding in the
            // lung cannot satisfy a request for a human finding in the heart.
            var matching = Set<String>()
            for (region, byLayer) in regions where filter.regions.isEmpty || filter.regions.contains(region) {
                for (layer, ids) in byLayer where filter.layers.isEmpty || filter.layers.contains(layer) {
                    matching.formUnion(ids)
                }
            }
            result.formIntersection(matching)
        }
        return result
    }
}
