//
//  SummaryHighlights.swift
//  NailVitals
//
//  The sentences on Summary's Highlights, worked out from the saved
//  numbers by fixed rules (never written by an AI), like the Health app's
//  "you're taking fewer steps than you normally do". A change is only
//  called out when it's bigger than how far the same finger usually moves
//  from day to day (Repeatability), and it's never "better" or "worse".
//
//  Plain logic, so Tools/signs-harness can test it.
//

import Foundation

nonisolated enum SummaryHighlights {

    /// The latest value against the average of the ones before.
    nonisolated struct Trend: Equatable {
        let sentence: String
        let latest: Double
        let average: Double
        /// Earlier assessments in the average.
        let earlier: Int
    }

    /// Needs the latest plus at least 2 earlier assessments of the same
    /// finger, measured by the same method version. The average uses up to
    /// the 5 assessments before the latest.
    /// - Parameter sessions: one finger's assessments, oldest first.
    static func trend(_ kind: SignKind, sessions: [ScanSession]) -> Trend? {
        guard let latest = sessions.last, let latestValue = latest.report.assessment.values[kind] else { return nil }
        let earlier = sessions.dropLast().filter { $0.methodVersion == latest.methodVersion }
            .compactMap { $0.report.assessment.values[kind] }.suffix(5)
        guard earlier.count >= 2, let range = Repeatability.range95[kind] else { return nil }
        let average = earlier.reduce(0, +) / Double(earlier.count)
        let name = kind.plainName.lowercased()
        let sentence: String
        if abs(latestValue - average) <= range {
            sentence = "Your \(name) is in line with your usual range."
        } else {
            let way = latestValue > average ? "higher" : "lower"
            sentence = "Your latest \(name) is \(way) than your usual range. Assess again with your finger held straight to check it."
        }
        return Trend(sentence: sentence, latest: latestValue, average: average, earlier: earlier.count)
    }

    /// How the measurement checks went in the last few assessments.
    nonisolated struct Checks: Equatable {
        let sentence: String
        let allPassed: Bool
    }

    /// - Parameter sessions: oldest first; the last `count` are used.
    static func checks(_ sessions: [ScanSession], count: Int = 3) -> Checks? {
        let recent = Array(sessions.suffix(count))
        let summaries = recent.map { CheckSummary(readings: $0.signs) }.filter { !$0.rows.isEmpty }
        guard !summaries.isEmpty else { return nil }
        var failures: [String: Int] = [:]
        for summary in summaries {
            for row in summary.rows where row.failed > 0 { failures[row.id, default: 0] += row.failed }
        }
        let n = summaries.count
        guard let worst = failures.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }) else {
            return Checks(sentence: n == 1 ? "All checks passed in your last assessment."
                                           : "All checks passed in your last \(n) assessments.", allPassed: true)
        }
        let check = ReadingQuality.Check(rawValue: worst.key)
        let label = check?.label ?? "same finger"
        return Checks(sentence: "\(label) didn't pass on \(worst.value) of your recent photos. \(fix(check))", allPassed: false)
    }

    /// What to do about a check that didn't pass.
    static func fix(_ check: ReadingQuality.Check?) -> String {
        switch check {
        case .sharp: return "Hold the phone a little farther from your finger and keep still."
        case .contrast: return "Use a plain background much lighter or darker than your skin."
        case .straight: return "Keep your finger straight, not bent at the tip."
        case .sideOn: return "Turn your hand so the nail faces sideways."
        case .clearCuticle: return "Hold your finger straight and side-on."
        case nil: return "Use the same finger each time."
        }
    }

    /// "Your next assessment reminder is on Thu, Dec 10." or the invitation
    /// to set one.
    static func nextAssessment(reminder: Date?, calendar: Calendar = .current) -> String {
        guard let reminder else { return "Assessing every few weeks builds your trend. A reminder can tell you when." }
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = calendar.timeZone
        return "Your next assessment reminder is on \(reminder.formatted(style))."
    }
}
