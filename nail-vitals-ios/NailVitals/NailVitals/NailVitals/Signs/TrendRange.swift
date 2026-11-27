//
//  TrendRange.swift
//  NailVitals
//
//  The 1M / 6M / 1Y picker on a sign's page: which assessments fall in the
//  chosen span. Plain logic, so Tools/signs-harness can test it.
//

import Foundation

nonisolated enum TrendRange: String, CaseIterable, Identifiable {
    case month, sixMonths, year

    var id: String { rawValue }

    /// The picker's label.
    var label: String {
        switch self {
        case .month: return "1M"
        case .sixMonths: return "6M"
        case .year: return "1Y"
        }
    }

    /// For VoiceOver and captions: "the last 6 months".
    var phrase: String {
        switch self {
        case .month: return "the last month"
        case .sixMonths: return "the last 6 months"
        case .year: return "the last year"
        }
    }

    private var months: Int {
        switch self {
        case .month: return 1
        case .sixMonths: return 6
        case .year: return 12
        }
    }

    /// The first moment inside the span.
    func start(now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .month, value: -months, to: now) ?? now
    }

    /// The assessments inside the span, in their original order. One dated
    /// after `now` (the clock was changed) still counts.
    func filter(_ sessions: [ScanSession], now: Date = Date(), calendar: Calendar = .current) -> [ScanSession] {
        let from = start(now: now, calendar: calendar)
        return sessions.filter { $0.date >= from }
    }
}
