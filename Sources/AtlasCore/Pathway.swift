import Foundation

/// One comparison stop contains claims sharing stage, branch, and measured endpoint.
/// A stage without a documented claim gets an explicit gap, which remains selectable.
public struct PathwayStep: Identifiable {
    public struct ID: Hashable {
        public let stage: Stage
        public let branch: String?
        public let endpoint: String?
    }

    public let id: ID
    public let left, right: [Claim]
}

extension Atlas {
    public func pathwaySteps(for drugID: String, alongside peerID: String? = nil,
                             branch: String? = nil) -> [PathwayStep] {
        let groups = pathway(for: drugID, alongside: peerID)
        return Stage.allCases.flatMap { stage -> [PathwayStep] in
            let scoped = groups.filter { $0.stage == stage && (branch == nil || $0.branch == branch) }
            if scoped.isEmpty {
                return [PathwayStep(id: .init(stage: stage, branch: branch, endpoint: nil), left: [], right: [])]
            }
            return scoped.flatMap { group in
                group.endpoints.map { endpoint in
                    PathwayStep(id: .init(stage: stage, branch: group.branch, endpoint: endpoint.id),
                                left: endpoint.left, right: endpoint.right)
                }
            }
        }
    }

    /// Use the named action or resulting node to find measured continuations within
    /// this drug's trace. Sharing a receptor, a display stage or a drug ID is insufficient.
    public func continuations(of claim: Claim, for drugID: String) -> [Claim] {
        let origins = Set([claim.event, claim.to].compactMap { $0 }).subtracting(drugs.keys)
        return trace(drugID).filter { $0.id != claim.id && origins.contains($0.from) }
    }
}
