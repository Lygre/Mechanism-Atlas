import Foundation

public enum KineticSource: String, Decodable {
    case study, label, index
}

public enum KineticPhase: String, Decodable, CaseIterable {
    case absorption, distribution, metabolism, elimination
    case peak, halfLife, effect, recovery, steadyState

    public var title: String {
        switch self {
        case .absorption: "Absorption"
        case .distribution: "Distribution"
        case .metabolism: "Metabolism"
        case .elimination: "Elimination"
        case .peak: "Time to peak concentration"
        case .halfLife: "Half-life"
        case .effect: "Observed effect"
        case .recovery: "Sample collection"
        case .steadyState: "Steady state"
        }
    }

    public var requiresTime: Bool {
        switch self {
        case .peak, .halfLife, .effect, .recovery, .steadyState: true
        default: false
        }
    }
}

/// Times remain in source units. A half-life is an interval and must never be
/// placed on the clock as an observed sample or an end of pharmacological effect.
public struct KineticFinding: Decodable {
    public let phase: KineticPhase
    public let time: String?
    public let detail, locator: String
}

public struct ConcentrationSample: Decodable, Identifiable {
    public var id: Double { minutes }
    public let minutes, value: Double
    public let variability: Double?
}

public struct ConcentrationSeries: Decodable {
    public let analyte, matrix, unit, note, locator: String
    public let samples: [ConcentrationSample]
}

/// One source and one route per profile. Never pool concentrations between
/// formulations, populations, or assay matrices, even for the same ingredient.
public struct KineticProfile: Decodable, Identifiable {
    public let id, drugID, route, formulation, population, context: String
    public let kind: KineticSource
    public let source: Source
    public let findings: [KineticFinding]
    public let series: ConcentrationSeries?

    /// Secondary data in this edition are restricted to the half-life column.
    /// Tie label citations to the exact product, even within the same route.
    fileprivate var sourceMatchesProfile: Bool {
        switch kind {
        case .index:
            guard let row = id.split(separator: "-").last.flatMap({ Int($0) }),
                  id == "\(drugID)/frdb-\(row)", findings.count == 1,
                  let measurement = findings.first, measurement.phase == .halfLife else { return false }
            return measurement.locator.contains("ID \(row) · pk_thalf_value")
        case .label:
            guard source.url.host == "dailymed.nlm.nih.gov",
                  let query = URLComponents(url: source.url, resolvingAgainstBaseURL: false)?.queryItems,
                  let setID = query.first(where: { $0.name == "setid" })?.value,
                  UUID(uuidString: setID) != nil else { return false }
            return id == "\(drugID)/spl-\(setID)-\(route.lowercased().replacingOccurrences(of: " ", with: "-"))"
        case .study:
            return true
        }
    }
}

public struct PharmacokineticsLibrary {
    private let byDrug: [String: [KineticProfile]]
    public var coveredDrugCount: Int { byDrug.count }

    public init(directory: URL, atlas: Atlas) throws {
        do {
            let data = try Data(contentsOf: directory.appendingPathComponent("kinetics.json"))
            try self.init(data: data, atlas: atlas)
        } catch {
            throw AtlasError("kinetics.json: \(error)")
        }
    }

    init(data: Data, atlas: Atlas) throws {
        let profiles = try JSONDecoder().decode([KineticProfile].self, from: data)
        func filled(_ values: [String]) -> Bool {
            values.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        var ids = Set<String>()
        guard !profiles.isEmpty else { throw AtlasError("Empty pharmacokinetics edition.") }
        for profile in profiles {
            guard let drug = atlas.drugs[profile.drugID], ids.insert(profile.id).inserted,
                  profile.id.hasPrefix(drug.id + "/"), profile.sourceMatchesProfile,
                  filled([profile.route, profile.formulation, profile.population, profile.context, profile.source.title]),
                  profile.source.url.scheme == "https", profile.source.url.host?.isEmpty == false,
                  !profile.findings.isEmpty || profile.series != nil else {
                throw AtlasError("Invalid pharmacokinetic profile \(profile.id).")
            }
            for finding in profile.findings {
                guard filled([finding.detail, finding.locator]),
                      finding.phase.requiresTime == (finding.time != nil),
                      finding.time.map({ filled([$0]) }) ?? true else {
                    throw AtlasError("Missing measurement context in \(profile.id).")
                }
            }
            if let series = profile.series {
                // A Cmax, Tmax or half-life in a label cannot generate a series.
                // Only positive, quantified samples in chronological order qualify.
                guard profile.kind == .study,
                      series.analyte.caseInsensitiveCompare(drug.name) == .orderedSame,
                      filled([series.matrix, series.unit, series.note, series.locator]),
                      series.samples.count >= 2 else {
                    throw AtlasError("Unattributed concentration series in \(profile.id).")
                }
                var prior: Double = -1
                for sample in series.samples {
                    guard sample.minutes.isFinite, sample.minutes >= 0, sample.minutes > prior,
                          sample.value.isFinite, sample.value > 0,
                          sample.variability.map({ $0.isFinite && $0 >= 0 }) ?? true else {
                        throw AtlasError("Invalid or out-of-order concentration sample in \(profile.id).")
                    }
                    prior = sample.minutes
                }
            }
        }
        byDrug = Dictionary(grouping: profiles, by: \.drugID)
    }

    public func profiles(for drugID: String) -> [KineticProfile] { byDrug[drugID] ?? [] }
}
