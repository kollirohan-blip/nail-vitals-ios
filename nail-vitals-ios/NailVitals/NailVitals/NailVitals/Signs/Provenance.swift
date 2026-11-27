//
//  Provenance.swift
//  NailVitals
//
//  What produced a saved result: which version of the measurement method,
//  which written spec, which limits and margins, and how the readings
//  were combined. Saved with every assessment so a result can always be
//  traced back to how it was made, and so results from different versions
//  of the method are never compared as if they were the same thing.
//
//  The written spec is docs/accuracy/measurement-spec.md in the repo.
//  Plain values only, so Tools/signs-harness can test it.
//

import Foundation

nonisolated struct Provenance: Codable, Equatable {
    /// Version of the clubbing measurement method
    /// (CheckupReport.clubbingAnalyzerVersion).
    var method: Int
    /// Version of the written measurement spec in force.
    var spec: String
    /// The limit applied to each sign, by SignKind.key.
    var limits: [String: Double]
    /// The "measure again" margin either side of each limit.
    var margins: [String: Double]
    /// Where the limits come from.
    var limitsSource: String
    /// How an assessment's value is picked from its readings.
    var aggregation: String
    /// The app's version and build, when known.
    var app: String?

    /// The written spec this build follows. Change it together with
    /// docs/accuracy/measurement-spec.md.
    static let specVersion = "2026-11-27"

    /// What this build would record for a result measured now.
    static func current(app: String? = nil) -> Provenance {
        var limits: [String: Double] = [:], margins: [String: Double] = [:]
        for kind in SignKind.allCases {
            limits[kind.key] = kind.threshold
            margins[kind.key] = kind.margin
        }
        return Provenance(method: CheckupReport.clubbingAnalyzerVersion, spec: specVersion,
                          limits: limits, margins: margins,
                          limitsSource: Source.myersFarquhar2001.short,
                          aggregation: "middle value of \(ClubbingAssessment.readingsForSteadyResult) or more readings; otherwise the latest reading",
                          app: app)
    }

    /// Results saved before provenance existed were all made by method 1.
    static let methodBeforeRecords = 1

    /// "Method 1 · spec 2026-11-16 · limits: Myers & Farquhar, JAMA 2001".
    var summary: String {
        "Method \(method) · spec \(spec) · limits: \(limitsSource)"
    }
}

nonisolated extension SignKind {
    /// A stable name for files and records.
    var key: String {
        switch self {
        case .lovibond: return "profile"
        case .hyponychial: return "hyponychial"
        case .depthRatio: return "depthRatio"
        }
    }
}
