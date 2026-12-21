import Foundation

enum ResearchWorkspaceKind: String, CaseIterable, Identifiable, Hashable {
    case research
    case creative

    var id: String { rawValue }
}

enum CreativeBoardTemplate: String, CaseIterable, Identifiable, Hashable {
    case fashionVintageLuxury
    case hairWigsMakeup
    case gothicGlam
    case victorianInteriors
    case photographyImageEditing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fashionVintageLuxury: "Fashion & Vintage Luxury"
        case .hairWigsMakeup: "Hair, Wigs & Makeup"
        case .gothicGlam: "Gothic-Glam"
        case .victorianInteriors: "Victorian Interiors"
        case .photographyImageEditing: "Photography & Image Editing"
        }
    }

    var symbol: String {
        switch self {
        case .fashionVintageLuxury: "hanger"
        case .hairWigsMakeup: "comb"
        case .gothicGlam: "moon.stars"
        case .victorianInteriors: "lamp.desk"
        case .photographyImageEditing: "camera"
        }
    }

    var brief: String {
        switch self {
        case .fashionVintageLuxury:
            "Collect silhouettes, materials, provenance, and references for a considered vintage-luxury direction."
        case .hairWigsMakeup:
            "Explore hair, wigs, makeup, materials, techniques, and reference looks."
        case .gothicGlam:
            "Develop a gothic-glam visual direction through contrasting references, textures, and details."
        case .victorianInteriors:
            "Study Victorian rooms, furnishings, architectural details, palettes, and historical references."
        case .photographyImageEditing:
            "Gather photography references, lighting notes, editing choices, and image-making experiments."
        }
    }
}

enum ResearchClaimCategory: String, CaseIterable, Identifiable, Hashable {
    case fact
    case observation
    case interpretation
    case hypothesis
    case unansweredQuestion = "question"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fact: "Fact"
        case .observation: "Observation"
        case .interpretation: "Interpretation"
        case .hypothesis: "Hypothesis"
        case .unansweredQuestion: "Question"
        }
    }
}

enum ResearchClaimReviewStatus: String, CaseIterable, Identifiable, Hashable {
    case proposed
    case accepted
    case rejected

    var id: String { rawValue }
}

enum ClaimSourceRelation: String, CaseIterable, Identifiable, Hashable {
    case supports
    case contradicts
    case contextual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .supports: "Supports"
        case .contradicts: "Contradicts"
        case .contextual: "Context"
        }
    }
}

struct ResearchWorkspace: Identifiable, Hashable {
    var id: UUID
    var name: String
    var kind: ResearchWorkspaceKind
    var template: CreativeBoardTemplate?
    var createdAt: Date
    var updatedAt: Date
}

struct ResearchClaim: Identifiable, Hashable {
    var id: UUID
    var workspaceID: UUID
    var category: ResearchClaimCategory
    var content: String
    var reviewStatus: ResearchClaimReviewStatus
    var isAIGenerated: Bool
    var analysisID: UUID?
    var boardPosition: CGPoint
    var createdAt: Date
    var updatedAt: Date
}

struct ResearchSource: Identifiable, Hashable {
    var id: UUID
    var workspaceID: UUID
    var title: String
    var sourceURI: String
    var excerpt: String
    var referenceID: UUID?
    var boardPosition: CGPoint
    var createdAt: Date
}

struct ResearchClaimSourceLink: Hashable {
    var claimID: UUID
    var sourceID: UUID
    var relation: ClaimSourceRelation
    var note: String
}

struct InvestigationEvent: Identifiable, Hashable {
    var id: UUID
    var workspaceID: UUID
    var occurredAt: Date
    var title: String
    var detail: String
    var sourceID: UUID?
    var createdAt: Date
}

enum ResearchAnalysisMode: String, CaseIterable, Identifiable, Hashable {
    case firstPrinciples
    case structuralFunctional
    case causalMechanistic
    case pattern
    case competingExplanation
    case evidenceEvaluation
    case visualExplanationDraft

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstPrinciples: "First principles"
        case .structuralFunctional: "Structural / functional"
        case .causalMechanistic: "Causal / mechanistic"
        case .pattern: "Pattern analysis"
        case .competingExplanation: "Competing explanations"
        case .evidenceEvaluation: "Evidence evaluation"
        case .visualExplanationDraft: "Visual explanation draft"
        }
    }

    var instructions: String {
        switch self {
        case .firstPrinciples:
            "Decompose the question into assumptions, foundational observations, and what remains unknown."
        case .structuralFunctional:
            "Describe the parts, their relationships, and the role each part appears to serve."
        case .causalMechanistic:
            "Separate observed sequence from inferred causation. Propose mechanisms only as hypotheses."
        case .pattern:
            "Identify repeated features and meaningful exceptions without treating coincidence as proof."
        case .competingExplanation:
            "Offer distinct explanations, the evidence each would predict, and what could disconfirm them."
        case .evidenceEvaluation:
            "Assess what each source supports or contradicts, its limits, and gaps. Do not upgrade interpretations to facts."
        case .visualExplanationDraft:
            "Draft a visual explanation outline from the supplied material. Label inferred links and unresolved questions."
        }
    }
}

enum ResearchAnalysisStatus: String, CaseIterable, Identifiable, Hashable {
    case proposed
    case accepted
    case rejected

    var id: String { rawValue }
}

struct ResearchAnalysis: Identifiable, Hashable {
    var id: UUID
    var workspaceID: UUID
    var mode: ResearchAnalysisMode
    var model: String
    var content: String
    var sourceIDs: [UUID]
    var status: ResearchAnalysisStatus
    var createdAt: Date
    var acceptedAt: Date?
}

struct ResearchWorkspaceSnapshot {
    var workspace: ResearchWorkspace
    var claims: [ResearchClaim]
    var sources: [ResearchSource]
    var links: [ResearchClaimSourceLink]
    var events: [InvestigationEvent]
    var analyses: [ResearchAnalysis]
}

struct ResearchAnalysisFailure: Error, LocalizedError {
    var message: String

    var errorDescription: String? { message }
}
