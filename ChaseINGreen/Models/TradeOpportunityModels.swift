//
//  TradeOpportunityModels.swift
//  ChaseINGreen
//
//  Created by Otis Young on 6/24/26.
//

import Foundation

struct TradeOpportunityRequest: Codable {
    let symbol: String
    let direction: String?
    let broker: String?
    let accountKey: String?
    var connectionID: String? = nil
    var providerSymbol: String? = nil
    let startingBalance: Double?
    let currentBalance: Double?
    let targetBalance: Double?
    let averageDailyProfit: Double?

    enum CodingKeys: String, CodingKey {
        case symbol, direction, broker
        case connectionID = "connection_id"
        case providerSymbol = "provider_symbol"
        case accountKey = "account_key"
        case startingBalance = "starting_balance"
        case currentBalance = "current_balance"
        case targetBalance = "target_balance"
        case averageDailyProfit = "average_daily_profit"
    }
}

struct TradeOpportunityAPIResponse: Codable {
    let success: Bool
    let opportunity: TradeOpportunityResponse
}

struct TradeOpportunityResponse: Codable {
    let symbol: String
    let bias: String
    let trend: String?
    let pressure: String?
    let setupQuality: String
    let setupType: String
    let runnerPotential: Bool
    let alertText: String

    let entryWindow: TradeOpportunityEntryWindow?
    let risk: TradeOpportunityRisk?
    let timing: TradeOpportunityTiming?
    let sizing: TradeOpportunitySizing?
    let accuracyContext: TradeOpportunityAccuracyContext?
    let internalNote: String?
    let decision: String?
    let passedGates: [String]?
    let failedGates: [String]?
    let hardVetoes: [String]?
    let dataNeeded: [String]?
    let decisionReasons: [String]?
    let waitingFor: [String]?
    let signalPresentation: TradeOpportunitySignalPresentation?

    var action: String {
        entryWindow?.type ?? setupType
    }

    var confidencePercent: Int? {
        accuracyContext?.availableConfidence
    }

    var riskDisplay: String {
        guard let score = risk?.availableRiskScore else {
            return risk?.estimatedPullbackRisk?.displayOpportunityValue ?? "Unavailable"
        }
        return "\(score)% • \((risk?.estimatedPullbackRisk ?? "risk").displayOpportunityValue)"
    }

    var timeDisplay: String {
        timing?.waitUrgency?.displayOpportunityValue
            ?? entryWindow?.type?.displayOpportunityValue
            ?? "Unavailable"
    }

    var reasoning: [String] {
        TradePresentationPolicy.uniqueReasoning([
            entryWindow?.message,
            timing?.message,
            sizing?.sizingNote,
        ])
    }

    var isConsolidation: Bool {
        setupQuality.lowercased() == "consolidation"
        || setupType.lowercased().contains("chop")
        || setupType.lowercased().contains("range")
        || setupType.lowercased().contains("sideways")
    }

    enum CodingKeys: String, CodingKey {
        case symbol, bias, trend, pressure
        case setupQuality = "setup_quality"
        case setupType = "setup_type"
        case runnerPotential = "runner_potential"
        case alertText = "alert_text"
        case entryWindow = "entry_window"
        case risk
        case timing
        case sizing
        case accuracyContext = "accuracy_context"
        case internalNote = "internal_note"
        case decision
        case passedGates = "passed_gates"
        case failedGates = "failed_gates"
        case hardVetoes = "hard_vetoes"
        case dataNeeded = "data_needed"
        case decisionReasons = "decision_reasons"
        case waitingFor = "waiting_for"
        case signalPresentation = "signal_presentation"
    }
}

struct TradeOpportunitySignalPresentation: Codable {
    var directionEvidence: DirectionalEvidence? = nil
    let structuralThesis: String
    let currentPressure: String
    let thesisCondition: String
    let evidenceConfirmation: String
    let tradeReadiness: String
    let authoritativeDirection: Bool
    let quoteProvider: String?
    let candleProviders: [String]
    let quoteObservedAt: String?
    let quoteFreshness: String?
    let candleConfirmationThrough: String?

    enum CodingKeys: String, CodingKey {
        case directionEvidence = "direction_evidence"
        case structuralThesis = "structural_thesis"
        case currentPressure = "current_pressure"
        case thesisCondition = "thesis_condition"
        case evidenceConfirmation = "evidence_confirmation"
        case tradeReadiness = "trade_readiness"
        case authoritativeDirection = "authoritative_direction"
        case quoteProvider = "quote_provider"
        case candleProviders = "candle_providers"
        case quoteObservedAt = "quote_observed_at"
        case quoteFreshness = "quote_freshness"
        case candleConfirmationThrough = "candle_confirmation_through"
    }

    var allowsAuthoritativeDirection: Bool {
        if let evidence = directionEvidence {
            return evidence.evidenceConfirmed == true && ["up", "down"].contains(evidence.direction ?? "")
        }
        return authoritativeDirection
            && evidenceConfirmation.lowercased() == "confirmed"
            && tradeReadiness.lowercased() == "ready"
    }
}

struct TradeOpportunityEntryWindow: Codable {
    let type: String?
    let low: Double?
    let high: Double?
    let trigger: Double?
    let message: String?
}

struct TradeOpportunityRisk: Codable {
    var scoreAvailability: [String: Bool]? = nil

    let invalidation: Double?
    let distanceToStop: Double?
    let estimatedPullbackRisk: String?
    let riskScore: Int?

    enum CodingKeys: String, CodingKey {
        case scoreAvailability = "score_availability"
        case invalidation
        case distanceToStop = "distance_to_stop"
        case estimatedPullbackRisk = "estimated_pullback_risk"
        case riskScore = "risk_score"
    }

    var availableRiskScore: Int? {
        return scoreAvailability?["risk_score"] == false ? nil : riskScore
    }
}

struct TradeOpportunityTiming: Codable {
    let avoidChasing: Bool?
    let waitUrgency: String?
    let pressure: String?
    let minutesLeft15m: Int?
    let minutesLeft1h: Int?
    let message: String?

    enum CodingKeys: String, CodingKey {
        case avoidChasing = "avoid_chasing"
        case waitUrgency = "wait_urgency"
        case pressure
        case minutesLeft15m = "minutes_left_15m"
        case minutesLeft1h = "minutes_left_1h"
        case message
    }
}

struct TradeOpportunitySizing: Codable {
    let suggestedSize: Double?
    let sizeProfile: String?
    let userCanOverride: Bool?
    let sizingNote: String?

    enum CodingKeys: String, CodingKey {
        case suggestedSize = "suggested_size"
        case sizeProfile = "size_profile"
        case userCanOverride = "user_can_override"
        case sizingNote = "sizing_note"
    }
}

struct TradeOpportunityAccuracyContext: Codable {
    var scoreAvailability: [String: Bool]? = nil

    let waitProbability: Int?
    let waitReadyProbability: Int?
    let downsidePressureProbability: Int?
    let fakeBreakoutProbability: Int?
    let confidence: Int?

    enum CodingKeys: String, CodingKey {
        case scoreAvailability = "score_availability"
        case waitProbability = "wait_probability"
        case waitReadyProbability = "wait_ready_probability"
        case downsidePressureProbability = "downside_pressure_probability"
        case fakeBreakoutProbability = "fake_breakout_probability"
        case confidence
    }

    var availableWaitProbability: Int? {
        return scoreAvailability?["wait_probability"] == false ? nil : waitProbability
    }

    var availableWaitReadyProbability: Int? {
        return scoreAvailability?["wait_ready_probability"] == false ? nil : waitReadyProbability
    }

    var availableDownsidePressureProbability: Int? {
        return scoreAvailability?["downside_pressure_probability"] == false ? nil : downsidePressureProbability
    }

    var availableFakeBreakoutProbability: Int? {
        return scoreAvailability?["fake_breakout_probability"] == false ? nil : fakeBreakoutProbability
    }

    var availableConfidence: Int? {
        return scoreAvailability?["confidence"] == false ? nil : confidence
    }
}

private extension String {
    var displayOpportunityValue: String {
        replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .capitalized
    }
}
