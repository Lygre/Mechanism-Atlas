import Foundation

/// The same systems drive library search, the anatomy filters and the accessible
/// region list. Whole-person findings have no specific anatomical coordinate.
public enum BodySystem: String, CaseIterable, Codable, Identifiable {
    case nervous = "Nervous system"
    case senses = "Special senses"
    case cardiovascular = "Cardiovascular"
    case respiratory = "Respiratory"
    case digestive = "Digestive"
    case urinary = "Urinary"
    case musculoskeletal = "Musculoskeletal"
    case integumentary = "Integumentary"
    case endocrine = "Endocrine"
    case immune = "Blood and immunity"
    case reproductive = "Reproductive"
    case systemic = "Whole person"

    public var id: Self { self }
    public var regions: [BodyRegion] { BodyRegion.allCases.filter { $0.system == self } }
}

extension BodyRegion {
    public var system: BodySystem {
        switch self {
        case .brain, .peripheralNerves: .nervous
        case .eye, .ear: .senses
        case .heart, .vessels: .cardiovascular
        case .lung: .respiratory
        case .gut, .liver: .digestive
        case .kidney, .bladder: .urinary
        case .muscle: .musculoskeletal
        case .skin: .integumentary
        case .endocrine: .endocrine
        case .blood: .immune
        case .reproductive: .reproductive
        case .systemic: .systemic
        }
    }

    var keywords: String {
        switch self {
        case .brain: "CNS central nervous system cerebral sleep"
        case .eye: "ocular vision pupil intraocular pressure retina"
        case .ear: "hearing auditory vestibular"
        case .heart: "cardiac pulse rhythm myocardium ECG"
        case .vessels: "circulation vascular blood pressure arteries veins"
        case .lung: "airways lungs bronchial breathing ventilation pulmonary"
        case .gut: "gastrointestinal GI bowel intestinal stomach esophagus salivary nausea"
        case .liver: "hepatic biliary"
        case .kidney: "renal kidneys nephron"
        case .bladder: "urine micturition detrusor"
        case .muscle: "skeletal neuromuscular"
        case .skin: "cutaneous sweat rash"
        case .endocrine: "hormone pituitary adrenal thyroid pancreas"
        case .blood: "immune hematologic platelets spleen marrow"
        case .reproductive: "uterus prostate ovary testis genital"
        case .peripheralNerves: "PNS autonomic ganglia"
        case .systemic: "systemic symptoms clinical scores"
        }
    }

    public static func matching(_ query: String) -> [Self] {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return allCases.filter {
            value.isEmpty || [$0.title, $0.system.rawValue, $0.keywords].contains {
                $0.localizedStandardContains(value)
            }
        }
    }
}

/// A named molecular target can be a family, a receptor complex, or a specific
/// protein. Only gene-specific assignments participate in exact gene search.
public struct StudyTarget: Identifiable {
    public let id, name, note: String
    public let genes: [String]
    public let role: String?

    var searchGenes: [String] { role == "Family example" ? [] : genes }

    var synonyms: [String] {
        switch id {
        case "op-mor": ["MOR", "mu opioid receptor", "MOP"]
        case "op-kor": ["KOR", "kappa opioid receptor", "KOP"]
        case "ext-target-oprd1": ["DOR", "delta opioid receptor"]
        case "st-net": ["NET", "noradrenaline transporter"]
        case "st-dat": ["DAT"]
        case "ad-sert": ["SERT", "5-HT transporter"]
        case "aut-ikr": ["hERG", "IKr"]
        case "aut-ache": ["AChE"]
        case "st-nach": ["nAChR"]
        case "ad-maob": ["MAO-B"]
        case "ext-target-maoa": ["MAO-A"]
        case "dis-nmda": ["N-methyl-D-aspartate", "NMDAR"]
        default: []
        }
    }

    // Accept Greek letters and subscripted textbook notation, as well as
    // keyboard equivalents such as "beta 2", "β₂" and "beta-2".
    static func normalize(_ text: String) -> String {
        // Most indexed fields are ASCII. Fold A-Z and retain a-z and digits
        // directly, falling back to the full Unicode rules on the first
        // non-ASCII byte. Both search surfaces use these same rules.
        var bytes = [UInt8]()
        bytes.reserveCapacity(text.utf8.count)
        for byte in text.utf8 {
            switch byte {
            case 48...57, 97...122: bytes.append(byte)
            case 65...90: bytes.append(byte + 32)
            case 128...: return normalizeUnicode(text)
            default: break
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func normalizeUnicode(_ text: String) -> String {
        var key = ""
        key.reserveCapacity(text.utf8.count)
        for character in text.lowercased().precomposedStringWithCompatibilityMapping {
            switch character {
            case "α": key += "alpha"
            case "β": key += "beta"
            case "γ": key += "gamma"
            case "μ": key += "mu"
            case "κ": key += "kappa"
            case "δ": key += "delta"
            default:
                if character.isNumber || character.isLetter { key.append(character) }
            }
        }
        return key
    }

    func match(_ query: String) -> Bool {
        let needle = Self.normalize(query)
        if needle.isEmpty { return query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let terms = [name] + synonyms + searchGenes
        return terms.contains { Self.normalize($0).contains(needle) }
    }
}

/// The claim ID is always in the selected drug's trace. For an active metabolite
/// it leads to the conversion, with the separate action identified by its subject.
public struct TargetLink: Identifiable {
    public let id: String
    public let claimID: String
    public let via: String?
    public let action: String
    public let isExample: Bool
}

struct DiscoveryIndex {
    let targets: [StudyTarget]
    private(set) var byTarget = [String: Set<String>]()
    private(set) var byRegion = [BodyRegion: [AnatomyLayer: Set<String>]]()

    init(targets: [StudyTarget], entries: [String: DrugAnatomy]) {
        for (id, entry) in entries {
            for target in entry.targets where !target.isExample { byTarget[target.id, default: []].insert(id) }
            for site in entry.sites {
                byRegion[site.region, default: [:]][site.layer, default: []].insert(id)
            }
        }
        let active = Set(byTarget.keys)
        self.targets = targets.filter { active.contains($0.id) }.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

extension AnatomyLibrary {
    public func targets(matching query: String = "") -> [StudyTarget] {
        query.isEmpty ? index.targets : index.targets.filter { $0.match(query) }
    }

    public func drugIDs(target: String) -> Set<String> { index.byTarget[target] ?? [] }
    public func drugIDs(region: BodyRegion, layer: AnatomyLayer) -> Set<String> {
        index.byRegion[region]?[layer] ?? []
    }
}
