import CryptoKit
import Foundation

public enum StudyTopic: String, Codable, CaseIterable, Identifiable {
    case anatomy, pathway, kinetics, molecule, evidence
    public var id: Self { self }
    public var title: String {
        switch self {
        case .anatomy: "Body map"
        case .pathway: "Mechanism"
        case .kinetics: "Pharmacokinetics"
        case .molecule: "Molecule"
        case .evidence: "Evidence"
        }
    }
}

public enum ReaderRoute: Codable, Hashable, Identifiable {
    case claim(String)
    case node(String)
    public var id: Self { self }
}

// The index computes one of these IDs per finding. Format each byte only once.
private let hexBytes = (0...255).map { String(format: "%02x", $0) }

/// Some edition records are numbered by position. Pin the observation itself for
/// scrolling instead. A reordered or removed finding must never point at a neighbor.
private func anchor(_ fields: String...) -> String {
    let digest = SHA256.hash(data: Data(fields.joined(separator: "\0").utf8))
    return digest.prefix(16).map { hexBytes[Int($0)] }.joined()
}

extension Evidence {
    public var readerAnchor: String { anchor(source, locator, measure, system, result) }
}

extension AnatomySite {
    public var readerAnchor: String {
        anchor(source.url.absoluteString, locator, title, detail, claimID ?? "")
    }
}

/// One window's place in a single drug. Only identifiers and small presentation
/// values cross launches. Playback always starts paused, even after resumption.
public struct StudySnapshot: Codable, Hashable {
    public let drugID: String
    public var topic: StudyTopic

    public var layer: AnatomyLayer = .humanEffect
    public var region: BodyRegion?
    public var focusedTarget: String?
    public var system: BodySystem?
    public var closeUp = false
    public var siteAnchor: String?

    public var branch: String?
    public var step: PathwayStep.ID?
    public var guideTarget: String?
    public var guideRow: Int?
    public var guideExpanded = false
    public var isGuide = false

    public var route: String?
    public var profileID: String?
    public var minutes: Double?

    public var molecule = MoleculeState()
    public var readerPath: [ReaderRoute] = []
    public var reading = false
    public var readerAnchor: String?
    public var sourceURL: URL?

    public init(drugID: String, topic: StudyTopic = .anatomy) {
        self.drugID = drugID
        self.topic = topic
    }

    /// Changing formulation, route or study invalidates the prior chart point,
    /// even when the two studies share a nominal collection time.
    public mutating func selectProfile(_ profile: KineticProfile?) {
        if let profile, profile.drugID != drugID { return }
        if profileID != profile?.id || route != profile?.route { minutes = nil }
        route = profile?.route
        profileID = profile?.id
    }
}

/// Pair a model digest with a feature's key and actual graph membership.
/// The feature's ordinal in the annotation list can change between editions.
private func occurrence(key: String, atoms: [Int], bonds: [Int]) -> String {
    [key, atoms.map(String.init).joined(separator: "-"),
     bonds.map(String.init).joined(separator: "-")].joined(separator: ".")
}

extension MoleculeAnnotations.Match {
    var occurrenceID: String { occurrence(key: key, atoms: atoms, bonds: bonds) }
}

extension MolecularFeature {
    public var occurrenceID: String { occurrence(key: key, atoms: atoms, bonds: bonds) }
}

public struct MoleculeState: Codable, Hashable {
    public var inspecting = false
    public var spatial = true
    public var showingPanel = true
    public var selectedAtom: Int?
    public var occurrenceID: String?
    public var fingerprint: String?
    public var camera = MoleculeCamera()
    public var diagram = DiagramCamera()
    public init() {}
}

/// Gestures and discrete controls edit the same pose on both renderers.
public struct MoleculeCamera: Codable, Hashable {
    public private(set) var yaw: Float = -0.23
    public private(set) var pitch: Float = 0.15
    public private(set) var zoom: Float = 1
    public init() {}

    public mutating func rotate(dx: Float, dy: Float) {
        guard dx.isFinite, dy.isFinite else { return }
        yaw = (yaw + dx).truncatingRemainder(dividingBy: 2 * .pi)
        pitch = min(.pi / 2, max(-.pi / 2, pitch + dy))
    }

    public mutating func magnify(by factor: Float) {
        guard factor.isFinite, factor > 0 else { return }
        zoom = min(2.8, max(0.45, zoom * factor))
    }

    var valid: Bool {
        abs(yaw) <= 2 * .pi && abs(pitch) <= .pi / 2 && (0.45...2.8).contains(zoom)
    }
}

/// Pan is a fraction of the full image, independent of window dimensions.
public struct DiagramCamera: Codable, Hashable {
    public private(set) var zoom: CGFloat = 1
    public private(set) var offset: CGSize = .zero
    public init() {}

    public mutating func magnify(by factor: CGFloat) {
        guard factor.isFinite, factor > 0 else { return }
        zoom = min(6, max(1, zoom * factor))
        if zoom == 1 { offset = .zero }
    }

    public mutating func pan(by delta: CGSize, in image: CGSize, viewport: CGSize) {
        let limit = CGSize(width: max(0, image.width - viewport.width) / 2,
                           height: max(0, image.height - viewport.height) / 2)
        func shift(_ offset: CGFloat, _ delta: CGFloat, _ size: CGFloat, _ limit: CGFloat) -> CGFloat {
            size > 0 ? min(limit, max(-limit, offset * size + delta)) / size : 0
        }
        offset.width = shift(offset.width, delta.width, image.width, limit.width)
        offset.height = shift(offset.height, delta.height, image.height, limit.height)
    }

    var valid: Bool {
        (1...6).contains(zoom) && abs(offset.width) <= 0.5 && abs(offset.height) <= 0.5
            && (zoom > 1 || offset == .zero)
    }
}
