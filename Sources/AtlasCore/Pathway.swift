import Foundation

/// Each stop groups findings by the authored stage, branch and endpoint of one
/// substance. A missing stage stays selectable so gaps remain visible to students.
public struct PathwayStep: Identifiable {
    public struct ID: Hashable, Codable {
        public let stage: Stage
        public let branch: String?
        public let endpoint: String?
    }

    public let id: ID
    public let claims: [Claim]
}

extension Atlas {
    public func pathwaySteps(for drugID: String, branch: String? = nil) -> [PathwayStep] {
        let claims = trace(drugID).filter { branch == nil || $0.branch == branch }
        return Stage.allCases.flatMap { stage -> [PathwayStep] in
            let stageClaims = claims.filter { $0.stage == stage }
            if stageClaims.isEmpty {
                return [PathwayStep(id: .init(stage: stage, branch: branch, endpoint: nil), claims: [])]
            }
            let grouped = Dictionary(grouping: stageClaims) {
                PathwayStep.ID(stage: stage, branch: $0.branch, endpoint: $0.to)
            }
            return grouped.keys.sorted {
                ($0.branch ?? "", $0.endpoint ?? "") < ($1.branch ?? "", $1.endpoint ?? "")
            }.map { PathwayStep(id: $0, claims: grouped[$0] ?? []) }
        }
    }

    /// Only an explicitly connected action or resulting node can lead to another
    /// finding. A stage sequence by itself has no causal meaning.
    public func continuations(of claim: Claim, for drugID: String) -> [Claim] {
        let route = trace(drugID)
        guard route.contains(where: { $0.id == claim.id }) else { return [] }
        let origins = [claim.event, claim.to].compactMap { $0 }.filter { drugs[$0] == nil }
        return route.filter { $0.id != claim.id && origins.contains($0.from) }
    }
}
