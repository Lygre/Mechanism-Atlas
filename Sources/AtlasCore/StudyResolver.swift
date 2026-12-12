import Foundation

/// A failed resolution is side-effect free. Callers replace the current study
/// only after this type has verified all of a destination's coordinates.
public struct StudyResolver {
    private let atlas: Atlas
    private let anatomy: AnatomyLibrary
    private let guide: GuideLibrary
    private let kinetics: PharmacokineticsLibrary
    private let molecules: MoleculeLibrary

    public init(atlas: Atlas, anatomy: AnatomyLibrary, guide: GuideLibrary,
                kinetics: PharmacokineticsLibrary, molecules: MoleculeLibrary) {
        self.atlas = atlas
        self.anatomy = anatomy
        self.guide = guide
        self.kinetics = kinetics
        self.molecules = molecules
    }

    public func resolve(_ url: URL) throws -> StudySnapshot {
        try resolve(StudyDestination(url: url))
    }

    /// A new destination never inherits an unrelated selection from history.
    /// Resolve on a background task for molecule links, which verify one asset.
    public func resolve(_ destination: StudyDestination) throws -> StudySnapshot {
        let id = destination.drugID
        guard let drug = atlas.drugs[id], let entry = anatomy.entry(for: id) else {
            throw AtlasError("This substance is unavailable in the installed edition.")
        }
        var study = StudySnapshot(drugID: id)
        study.layer = entry.initialLayer
        study.selectProfile(kinetics.profiles(for: id).first)
        let missing = AtlasError("The selected finding is unavailable for \(drug.name) in this edition.")
        switch destination.location {
        case .drug: break
        case .topic(let topic): study.topic = topic
        case .layer(let layer): study.layer = layer
        case .organ(let region, let layer):
            // Every body region has a view, including explicit gaps. Only a
            // specific observation requires a record in the selected layer.
            study.region = region
            study.layer = layer
        case .site(let region, let layer, let anchor):
            guard entry.sites(in: layer).contains(where: {
                $0.region == region && $0.readerAnchor == anchor
            }) else { throw missing }
            study.region = region
            study.layer = layer
            study.siteAnchor = anchor
        case .target(let target), .targetInRegion(let target, _):
            guard let link = entry.targets.first(where: { $0.id == target && !$0.isExample }) else {
                throw AtlasError("This edition has no matching pathway target for \(drug.name).")
            }
            study.layer = .targetDistribution
            study.focusedTarget = target
            if case .targetInRegion(_, let region) = destination.location { study.region = region }
            study.step = atlas.pathwaySteps(for: id).first { step in
                step.claims.contains { $0.id == link.claimID }
            }?.id
        case .guide(let target, let row):
            guard hasInteraction(drugID: id, target: target, row: row) else {
                throw AtlasError("This edition has no matching Guide assay for \(drug.name).")
            }
            study.topic = .pathway
            study.guideExpanded = true
            study.isGuide = true
            study.guideTarget = target
            study.guideRow = row
        case .step(let step, let branch):
            guard hasStep(drugID: id, step: step, branch: branch) else { throw missing }
            study.topic = .pathway
            study.branch = branch
            study.step = step
        case .claim(let claim), .citation(let claim, _):
            guard let record = atlas.trace(id).first(where: { $0.id == claim }) else { throw missing }
            if case .citation(_, let anchor) = destination.location {
                guard record.evidence.contains(where: { $0.readerAnchor == anchor }) else { throw missing }
                study.readerAnchor = anchor
            }
            study.topic = .evidence
            study.readerPath = [.claim(claim)]
            study.reading = true
        case .node(let node):
            guard !atlas.related(to: node, for: id).isEmpty else { throw missing }
            study.topic = .evidence
            study.readerPath = [.node(node)]
            study.reading = true
        case .source(let source):
            guard hasSource(drug: drug, entry: entry, url: source) else { throw missing }
            study.topic = .evidence
            study.sourceURL = source
        case .kinetics(let profile, let minutes):
            guard let selected = kinetics.profiles(for: id).first(where: { $0.id == profile }),
                  minutes == nil || selected.series?.samples.contains(where: { $0.minutes == minutes }) == true else {
                throw AtlasError("This profile or measured sample is unavailable for \(drug.name).")
            }
            study.topic = .kinetics
            study.selectProfile(selected)
            study.minutes = minutes
        case .atom, .group, .member:
            study.topic = .molecule
            study.molecule = try resolveStructure(destination)
        }
        return study
    }

    private func hasInteraction(drugID: String, target: String, row: Int?) -> Bool {
        guide.interactions(for: drugID).contains { $0.targetID == target && (row == nil || row == $0.id) }
    }

    private func hasStep(drugID: String, step: PathwayStep.ID, branch: String?) -> Bool {
        if let branch, !atlas.trace(drugID).contains(where: { $0.branch == branch }) { return false }
        return atlas.pathwaySteps(for: drugID, branch: branch).contains { $0.id == step }
    }

    private func hasSource(drug: Drug, entry: DrugAnatomy, url: URL) -> Bool {
        entry.reviewSources.contains { $0.url == url } ||
            (drug.listing?.sources ?? []).contains { atlas.sources[$0]?.url == url }
    }

    private func resolveStructure(_ destination: StudyDestination) throws -> MoleculeState {
        let missing = AtlasError("This atom or annotated group is unavailable in the installed structure.")
        guard let model = try? molecules.molecule(for: destination.drugID) else { throw missing }
        var state = MoleculeState()
        state.inspecting = true
        state.fingerprint = model.fingerprint

        switch destination.location {
        case .atom(let index, let fingerprint):
            guard fingerprint == model.fingerprint, model.atoms.indices.contains(index) else { throw missing }
            state.selectedAtom = index
        case .group(let key, let occurrence, let fingerprint):
            guard (occurrence == nil && fingerprint == nil) ||
                    (occurrence != nil && fingerprint == model.fingerprint) else { throw missing }
            let matches = model.features.filter { $0.key == key && (occurrence == nil || $0.occurrenceID == occurrence) }
            guard matches.count == 1, let feature = matches.first else { throw missing }
            state.occurrenceID = feature.occurrenceID
            state.selectedAtom = feature.atoms.first
        case .member(let index, let key, let occurrence, let fingerprint):
            guard fingerprint == model.fingerprint, model.features.contains(where: {
                $0.key == key && $0.occurrenceID == occurrence && $0.atoms.contains(index)
            }) else { throw missing }
            state.occurrenceID = occurrence
            state.selectedAtom = index
        default: throw missing
        }
        return state
    }

    /// Validate each saved topic independently. A removed record must not erase
    /// a still-valid selection elsewhere in the same study. Use a background
    /// task for restoration when an atom or feature needs model verification.
    public func restore(_ snapshot: StudySnapshot) -> StudySnapshot? {
        let id = snapshot.drugID
        guard let drug = atlas.drugs[id], let entry = anatomy.entry(for: id) else { return nil }
        var study = snapshot
        let focus = entry.targets.first { $0.id == study.focusedTarget }
        study.focusedTarget = focus?.id
        if let region = study.region, let system = study.system, region.system != system { study.system = nil }
        if study.region == .systemic { study.closeUp = false }
        if let anchor = study.siteAnchor, !entry.sites(in: study.layer, focusedOn: focus).contains(where: {
            $0.region == study.region && $0.readerAnchor == anchor
        }) { study.siteAnchor = nil }
        if let branch = study.branch, !atlas.trace(id).contains(where: { $0.branch == branch }) {
            study.branch = nil
            study.step = nil
        }
        if let step = study.step, !hasStep(drugID: id, step: step, branch: study.branch) { study.step = nil }
        if let target = study.guideTarget, !hasInteraction(drugID: id, target: target, row: study.guideRow) {
            study.guideTarget = nil
        }
        if study.guideTarget == nil {
            study.guideRow = nil
            study.isGuide = false
        }
        if guide.interactions(for: id).isEmpty { study.guideExpanded = false }
        if !study.guideExpanded { study.isGuide = false }

        let profiles = kinetics.profiles(for: id)
        if let selected = profiles.first(where: { $0.id == study.profileID && $0.route == study.route }) {
            if selected.series?.samples.contains(where: { $0.minutes == study.minutes }) != true { study.minutes = nil }
        } else {
            study.selectProfile(nil)
            study.minutes = nil
        }
        if let source = study.sourceURL, !hasSource(drug: drug, entry: entry, url: source) { study.sourceURL = nil }
        restoreReader(&study)
        study.molecule = restoreStructure(study.molecule, drugID: id)
        return study
    }

    private func restoreStructure(_ saved: MoleculeState, drugID: String) -> MoleculeState {
        var state = saved
        if !state.camera.valid { state.camera = MoleculeCamera() }
        if !state.diagram.valid { state.diagram = DiagramCamera() }
        guard state.selectedAtom != nil || state.occurrenceID != nil else {
            // No coordinate in this snapshot depends on a particular atom order.
            state.fingerprint = nil
            return state
        }
        guard let model = try? molecules.molecule(for: drugID),
              model.fingerprint == state.fingerprint else { return MoleculeState() }
        if let atom = state.selectedAtom, !model.atoms.indices.contains(atom) { return MoleculeState() }
        if let occurrence = state.occurrenceID, !model.features.contains(where: { feature in
            feature.occurrenceID == occurrence && (state.selectedAtom.map(feature.atoms.contains) ?? true)
        }) { return MoleculeState() }
        return state
    }

    /// A page is reachable only through a claim's own endpoints or a node's
    /// adjacent claims in this drug's trace. Preserve the longest valid prefix.
    private func restoreReader(_ study: inout StudySnapshot) {
        let claims = atlas.trace(study.drugID)
        var path = [ReaderRoute]()
        var adjacent = claims
        var endpoints: [String]?
        pages: for page in study.readerPath {
            guard !path.contains(page) else { break }
            switch page {
            case .claim(let id):
                guard endpoints == nil, let claim = adjacent.first(where: { $0.id == id }) else { break pages }
                endpoints = [claim.from, claim.to, claim.event].compactMap { $0 }
            case .node(let id):
                guard path.isEmpty || endpoints?.contains(id) == true else { break pages }
                adjacent = atlas.related(to: id, for: study.drugID)
                guard !adjacent.isEmpty else { break pages }
                endpoints = nil
            }
            path.append(page)
        }
        if path != study.readerPath { study.readerAnchor = nil }
        study.readerPath = path
        if path.isEmpty { study.reading = false }
        if let anchor = study.readerAnchor {
            switch path.last {
            case .claim(let id):
                if atlas.claims[id]?.evidence.contains(where: { $0.readerAnchor == anchor }) != true {
                    study.readerAnchor = nil
                }
            case .node:
                if !adjacent.contains(where: { $0.id == anchor }) { study.readerAnchor = nil }
            case nil: study.readerAnchor = nil
            }
        }
    }

    /// Creating a share link never loads assets. For a previously validated
    /// model, the occurrence ID carries its annotation key and exact membership.
    public func url(for snapshot: StudySnapshot) -> URL? {
        guard let location = publicLocation(snapshot) else { return nil }
        return StudyDestination(drugID: snapshot.drugID, location: location).url
    }

    private func publicLocation(_ study: StudySnapshot) -> StudyLocation? {
        if study.reading, let last = study.readerPath.last {
            switch last {
            case .claim(let id):
                if let anchor = study.readerAnchor { return .citation(claim: id, source: anchor) }
                return .claim(id)
            case .node(let id): return .node(id)
            }
        }
        switch study.topic {
        case .anatomy:
            if let region = study.region, let anchor = study.siteAnchor {
                return .site(region, study.layer, id: anchor)
            }
            if study.layer == .targetDistribution, let id = study.focusedTarget,
               anatomy.drugIDs(target: id).contains(study.drugID) {
                if let region = study.region { return .targetInRegion(id, region) }
                return .target(id)
            }
            if let region = study.region { return .organ(region, study.layer) }
            if study.layer != anatomy.entry(for: study.drugID)?.initialLayer { return .layer(study.layer) }
            return .drug
        case .pathway:
            if study.isGuide, let target = study.guideTarget { return .guide(target: target, row: study.guideRow) }
            if let step = study.step { return .step(step, branch: study.branch) }
        case .kinetics:
            if let profile = study.profileID { return .kinetics(profile: profile, minutes: study.minutes) }
        case .molecule:
            let state = study.molecule
            if let occurrence = state.occurrenceID {
                guard let key = occurrence.split(separator: ".").first, let model = state.fingerprint else { return nil }
                if let atom = state.selectedAtom {
                    return .member(index: atom, key: String(key), occurrence: occurrence, fingerprint: model)
                }
                return .group(key: String(key), occurrence: occurrence, fingerprint: model)
            }
            if let atom = state.selectedAtom {
                guard let model = state.fingerprint else { return nil }
                return .atom(index: atom, fingerprint: model)
            }
        case .evidence:
            if let source = study.sourceURL { return .source(source) }
        }
        return .topic(study.topic)
    }
}
