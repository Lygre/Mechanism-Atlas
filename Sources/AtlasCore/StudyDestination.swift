import Foundation

/// Locations contain only public catalog coordinates. In particular the camera,
/// disclosure state, previous reader pages and personal library never enter a URL.
public enum StudyLocation: Hashable {
    case drug
    case topic(StudyTopic)
    case layer(AnatomyLayer)
    case organ(BodyRegion, AnatomyLayer)
    case site(BodyRegion, AnatomyLayer, id: String)
    case target(String)
    case targetInRegion(String, BodyRegion)
    case guide(target: String, row: Int? = nil)
    case step(PathwayStep.ID, branch: String?)
    case claim(String)
    case citation(claim: String, source: String)
    case node(String)
    case source(URL)
    case kinetics(profile: String, minutes: Double? = nil)
    case atom(index: Int, fingerprint: String)
    case group(key: String, occurrence: String? = nil, fingerprint: String? = nil)
    case member(index: Int, key: String, occurrence: String, fingerprint: String)
}

/// Search, directory buttons and incoming URLs identify the same destinations.
/// Parsing checks the v1 grammar. StudyResolver verifies the full destination
/// against the selected drug before any navigation or history mutation.
public struct StudyDestination: Hashable {
    public let drugID: String
    public let location: StudyLocation

    public init(drugID: String, location: StudyLocation = .drug) {
        self.drugID = drugID
        self.location = location
    }

    public init(url: URL) throws {
        let invalid = AtlasError("This study link is incomplete or has incompatible selections.")
        guard url.absoluteString.utf8.count <= 8192,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme?.lowercased() == "mechanismatlas", parts.host == "v1",
              parts.user == nil, parts.password == nil, parts.port == nil, parts.fragment == nil else {
            throw AtlasError("This version of Mechanism Atlas can open only v1 study links.")
        }
        let path = parts.percentEncodedPath.components(separatedBy: "/")
        guard (3...4).contains(path.count), path[0].isEmpty, path[1] == "drug",
              Self.validID(path[2]) else { throw invalid }
        var values = [String: String]()
        for item in parts.queryItems ?? [] {
            guard let value = item.value, !value.isEmpty,
                  values.updateValue(value, forKey: item.name) == nil else { throw invalid }
        }
        func take(_ key: String) -> String? { values.removeValue(forKey: key) }
        func required(_ key: String) throws -> String {
            guard let value = take(key) else { throw invalid }
            return value
        }
        func number(_ text: String) throws -> Int {
            guard let value = Int(text), value >= 0, String(value) == text else { throw invalid }
            return value
        }

        let location: StudyLocation
        switch path.count == 3 ? nil : path.last {
        case nil: location = .drug
        case "anatomy" where !values.isEmpty:
            guard let layer = try AnatomyLayer(rawValue: required("layer")) else { throw invalid }
            location = .layer(layer)
        case "organ":
            guard let region = try BodyRegion(rawValue: required("region")),
                  let layer = try AnatomyLayer(rawValue: required("layer")) else { throw invalid }
            if let site = take("site") { location = .site(region, layer, id: site) }
            else { location = .organ(region, layer) }
        case "target":
            let id = try required("id")
            if let name = take("region") {
                guard let region = BodyRegion(rawValue: name) else { throw invalid }
                location = .targetInRegion(id, region)
            } else { location = .target(id) }
        case "guide":
            location = try .guide(target: required("target"), row: take("row").map(number))
        case "pathway" where !values.isEmpty:
            guard let stage = try Stage(rawValue: required("stage")) else { throw invalid }
            let step = PathwayStep.ID(stage: stage, branch: take("branch"), endpoint: take("endpoint"))
            location = .step(step, branch: take("filter"))
        case "claim":
            let id = try required("id")
            if let source = take("source") { location = .citation(claim: id, source: source) }
            else { location = .claim(id) }
        case "node": location = .node(try required("id"))
        case "source":
            guard let source = try URL(string: required("url")) else { throw invalid }
            location = .source(source)
        case "kinetics" where !values.isEmpty:
            let profile = try required("profile")
            if let value = take("minutes") {
                guard let time = Double(value), time.isFinite, time >= 0 else { throw invalid }
                location = .kinetics(profile: profile, minutes: time)
            } else { location = .kinetics(profile: profile) }
        case "molecule" where !values.isEmpty:
            // A key alone names a unique annotated group. Every atom or specific
            // occurrence is meaningful only within the pinned, ordered model.
            let atom = try take("atom").map(number)
            let group = take("group")
            let occurrence = take("occurrence")
            let fingerprint = take("model")
            switch (atom, group, occurrence, fingerprint) {
            case let (index?, nil, nil, digest?):
                location = .atom(index: index, fingerprint: digest)
            case let (nil, key?, nil, nil):
                location = .group(key: key)
            case let (nil, key?, id?, digest?):
                location = .group(key: key, occurrence: id, fingerprint: digest)
            case let (index?, key?, id?, digest?):
                location = .member(index: index, key: key, occurrence: id, fingerprint: digest)
            default: throw invalid
            }
        default:
            guard let name = path.last, let topic = StudyTopic(rawValue: name) else { throw invalid }
            location = .topic(topic)
        }
        guard values.isEmpty else { throw invalid }
        self.init(drugID: path[2], location: location)
    }

    private static func validID(_ id: String) -> Bool {
        !id.isEmpty && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    public var url: URL? {
        guard Self.validID(drugID) else { return nil }
        var parts = URLComponents()
        parts.scheme = "mechanismatlas"
        parts.host = "v1"
        parts.path = "/drug/" + drugID
        var query = [URLQueryItem]()
        func add(_ name: String, _ value: String?) {
            if let value { query.append(URLQueryItem(name: name, value: value)) }
        }
        func organ(_ region: BodyRegion, _ layer: AnatomyLayer) {
            parts.path += "/organ"
            add("region", region.rawValue)
            add("layer", layer.rawValue)
        }
        switch location {
        case .drug: break
        case .topic(let topic): parts.path += "/" + topic.rawValue
        case .layer(let layer):
            parts.path += "/anatomy"
            add("layer", layer.rawValue)
        case .organ(let region, let layer): organ(region, layer)
        case .site(let region, let layer, let id):
            organ(region, layer)
            add("site", id)
        case .target(let id):
            parts.path += "/target"
            add("id", id)
        case .targetInRegion(let id, let region):
            parts.path += "/target"
            add("id", id)
            add("region", region.rawValue)
        case .guide(let target, let row):
            parts.path += "/guide"
            add("target", target)
            add("row", row.map(String.init))
        case .step(let step, let branch):
            parts.path += "/pathway"
            add("stage", step.stage.rawValue)
            add("branch", step.branch)
            add("endpoint", step.endpoint)
            add("filter", branch)
        case .claim(let id):
            parts.path += "/claim"
            add("id", id)
        case .citation(let id, let source):
            parts.path += "/claim"
            add("id", id)
            add("source", source)
        case .node(let id):
            parts.path += "/node"
            add("id", id)
        case .source(let url):
            parts.path += "/source"
            add("url", url.absoluteString)
        case .kinetics(let profile, let minutes):
            parts.path += "/kinetics"
            add("profile", profile)
            if let minutes {
                add("minutes", Int(exactly: minutes).map(String.init) ?? String(minutes))
            }
        case .atom(let index, let digest):
            parts.path += "/molecule"
            add("atom", String(index))
            add("model", digest)
        case .group(let key, let occurrence, let digest):
            parts.path += "/molecule"
            add("group", key)
            add("occurrence", occurrence)
            add("model", digest)
        case .member(let index, let key, let occurrence, let digest):
            parts.path += "/molecule"
            add("atom", String(index))
            add("group", key)
            add("occurrence", occurrence)
            add("model", digest)
        }
        if !query.isEmpty {
            parts.queryItems = query
            // Keep slashes inside profile IDs and literal plus signs intact in
            // clients that interpret the query using form-encoding rules.
            parts.percentEncodedQuery = parts.percentEncodedQuery?
                .replacingOccurrences(of: "/", with: "%2F")
                .replacingOccurrences(of: "+", with: "%2B")
        }
        return parts.url
    }
}
