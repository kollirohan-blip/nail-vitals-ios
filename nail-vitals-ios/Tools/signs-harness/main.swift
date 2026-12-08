// Named checks for the sign model (Signs/) and the history file
// (Session/). Build and run with ../test.sh. Exit code 1 if any check fails.
import CoreGraphics
import Foundation

var failures = 0
func check(_ name: String, _ body: () -> Bool) {
    if body() { print("PASS  \(name)") } else { print("FAIL  \(name)"); failures += 1 }
}

func reading(_ lovibond: Double, _ hyponychial: Double, _ ratio: Double) -> FingerSigns {
    FingerSigns(lovibond: lovibond, hyponychial: hyponychial, depthRatio: ratio)
}

// MARK: - CheckupReport

check("typicalSession") {
    let r = CheckupReport(readings: [reading(166, 179, 0.84), reading(167, 178, 0.83), reading(166.5, 180, 0.85)])
    return r.results.count == 1 && r.results[0].sign == .clubbing && r.results[0].state == .typical
        && r.results[0].valueText == "166.5°" && r.overall == .typical && r.headline == "Nothing stood out today"
}
check("twoSignsAboveIsWorthDiscussing") {
    let r = CheckupReport(readings: [reading(185, 196, 0.9), reading(186, 197, 0.9), reading(184, 195, 0.9)])
    return r.results[0].state == .worthDiscussing && r.overall == .worthDiscussing
}
check("nothingMeasuredIsNotTypical") {
    let r = CheckupReport(readings: [FingerSigns()])
    return r.results[0].state == .couldntCheck && r.overall == .couldntCheck && r.measuredCount == 0
        && r.headline == "Couldn't check this time"
}
check("noDipShowsAtLeast180") {
    var a = reading(180, 196, 1.05)
    a.noCuticleDip = true
    return CheckupReport(readings: [a, a, a]).results[0].valueText == "≥180°"
}
check("couldntCheckNeverRaisesTheBanner") {
    let extra = [SignResult(sign: .refill, state: .couldntCheck, value: nil, valueText: nil, reason: "Hand moved", analyzerVersion: 1)]
    let r = CheckupReport(readings: [reading(166, 179, 0.84)], extra: extra, enabled: [.clubbing, .refill])
    return r.results.count == 2 && r.overall == .typical && r.measuredCount == 1
}
check("disabledSignsAreHidden") {
    let extra = [SignResult(sign: .pallor, state: .worthDiscussing, value: 1, valueText: "1", reason: nil, analyzerVersion: 1)]
    let r = CheckupReport(readings: [reading(166, 179, 0.84)], extra: extra)
    return r.results.map(\.sign) == [.clubbing] && r.overall == .typical
}
check("mostSeriousMeasuredStateWins") {
    let extra = [SignResult(sign: .refill, state: .measureAgain, value: 2.4, valueText: "2.4 s", reason: nil, analyzerVersion: 1)]
    return CheckupReport(readings: [reading(166, 179, 0.84)], extra: extra, enabled: [.clubbing, .refill]).overall == .measureAgain
}
check("groups") {
    NailSign.refill.group == .circulation && NailSign.tipBands.group == .colour && NailSign.spoonNails.group == .shape
        && NailSign.schamroth.group == .extra
}
check("resultsInAGroup") {
    let extra = [SignResult(sign: .refill, state: .typical, value: 1.4, valueText: "1.4 s", reason: nil, analyzerVersion: 1)]
    let r = CheckupReport(readings: [reading(166, 179, 0.84)], extra: extra, enabled: [.clubbing, .refill])
    return r.results(in: .shape).map(\.sign) == [.clubbing] && r.results(in: .circulation).map(\.sign) == [.refill]
        && r.results(in: .colour).isEmpty
}
check("everyStateHasItsOwnWordAndIcon") {
    let all: [SignState] = [.typical, .measureAgain, .worthDiscussing, .couldntCheck]
    return Set(all.map(\.label)).count == 4 && Set(all.map(\.symbol)).count == 4
        && SignState.couldntCheck.symbol == "minus.circle" && SignState.typical.symbol == "checkmark.circle"
}

// MARK: - History file

let oldHistory = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","date":"2026-10-02T18:00:00Z","hand":"right","readings":[{"lovibond":166.4,"hyponychial":179.1,"depthRatio":0.84,"noCuticleDip":false}]}]"#

check("oldHistoryLoads") {
    let s = ScanHistory.decode(Data(oldHistory.utf8))
    return s.count == 1 && s[0].extraSigns == nil && s[0].report.results.map(\.sign) == [.clubbing]
        && s[0].readings.first?.lovibond == 166.4
}
check("unknownSignIsDropped") {
    // A result written by a newer build of the app.
    let newer = oldHistory.replacingOccurrences(
        of: #""hand":"right","#,
        with: #""hand":"right","extraSigns":[{"sign":"futureSign","state":"typical","analyzerVersion":1},{"sign":"refill","state":"typical","value":1.4,"valueText":"1.4 s","analyzerVersion":1}],"#)
    let s = ScanHistory.decode(Data(newer.utf8))
    return s.count == 1 && s[0].extraSigns?.map(\.sign) == [.refill]
}
check("unknownStateIsDropped") {
    let newer = oldHistory.replacingOccurrences(
        of: #""hand":"right","#,
        with: #""hand":"right","extraSigns":[{"sign":"refill","state":"futureState","analyzerVersion":1}],"#)
    let s = ScanHistory.decode(Data(newer.utf8))
    return s.count == 1 && s[0].extraSigns?.isEmpty == true
}
check("historyRoundTrip") {
    let refill = SignResult(sign: .refill, state: .typical, value: 1.4, valueText: "1.4 s", reason: nil, analyzerVersion: 1)
    let session = ScanSession(date: Date(timeIntervalSince1970: 1_790_000_000), hand: "left",
                              readings: [StoredReading(reading(166, 179, 0.84))], extraSigns: [refill])
    guard let data = ScanHistory.encode([session]) else { return false }
    return ScanHistory.decode(data) == [session]
}
check("damagedFileGivesNoSessions") {
    ScanHistory.decode(Data("{ not json".utf8)).isEmpty
}

check("damagedFileIsKeptAsideNotOverwritten") {
    // A history file the app can't read must survive the next save.
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nv-history-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("History.json")
    try? Data("{ not json".utf8).write(to: url)
    let history = ScanHistory(url: url)
    history.add(readings: [reading(166, 179, 0.84)], hand: .right)
    let kept = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    let aside = kept.first { $0.hasPrefix("History-unreadable") }
    let asideText = aside.flatMap { try? String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8) }
    return history.sessions.count == 1 && asideText == "{ not json" && ScanHistory(url: url).sessions.count == 1
}
check("addKeepsExtraSigns") {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nv-history-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("History.json")
    let refill = SignResult(sign: .refill, state: .typical, value: 1.4, valueText: "1.4 s", reason: nil, analyzerVersion: 1)
    ScanHistory(url: url).add(readings: [reading(166, 179, 0.84)], hand: .left, extra: [refill])
    let reloaded = ScanHistory(url: url).sessions
    return reloaded.count == 1 && reloaded[0].extraSigns == [refill] && reloaded[0].hand == "left"
}

// MARK: - Accuracy lines (validation.json)

/// The app source folder, passed by test.sh.
let appFolder = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

check("validationParses") {
    guard let data = FileManager.default.contents(atPath: appFolder + "/Signs/validation.json") else { return false }
    let all = ValidationData.parse(data)
    guard let clubbing = all[.clubbing] else { return false }
    // 6 lines: the "a scan vs your own average" ± line is held off the card
    // until the December repeat scans settle it (decided Dec 7, 2026).
    return clubbing.lines.count == 6 && clubbing.lines[1].label == "Passed every check"
        && !clubbing.lines.contains { $0.value.contains("±") }
        && clubbing.lines[1].value == "84, none flagged" && clubbing.note?.isEmpty == false
}
check("validationOnlyCoversKnownSigns") {
    // An entry for a sign this build doesn't know is skipped, the rest stay.
    let json = #"[{"sign":"futureSign","updated":"2027-01-01","lines":[]},{"sign":"refill","updated":"2026-12-01","lines":[{"label":"Videos timed by hand","value":"40"}]}]"#
    let all = ValidationData.parse(Data(json.utf8))
    return all.count == 1 && all[.refill]?.lines.first?.value == "40"
}
check("brokenValidationFileGivesNothing") {
    ValidationData.parse(Data(#"{"broken""#.utf8)).isEmpty
}

// MARK: - Home wording

var utc = Calendar(identifier: .gregorian)
utc.timeZone = TimeZone(identifier: "UTC")!
func day(_ text: String) -> Date { ISO8601DateFormatter().date(from: text + "T12:00:00Z")! }
let now = day("2026-11-12")

check("noCheckupsYet") {
    CheckupWording.lastCheckupLine(date: nil, overall: nil, now: now, calendar: utc) == "No assessments yet"
}
check("lastCheckupToday") {
    CheckupWording.lastCheckupLine(date: day("2026-11-12"), overall: .typical, now: now, calendar: utc)
        == "Last assessment today · nothing stood out"
}
check("lastCheckupYesterday") {
    CheckupWording.lastCheckupLine(date: day("2026-11-11"), overall: .measureAgain, now: now, calendar: utc)
        == "Last assessment yesterday · measure again"
}
check("lastCheckupDaysAgo") {
    CheckupWording.lastCheckupLine(date: day("2026-11-09"), overall: .typical, now: now, calendar: utc)
        == "Last assessment 3 days ago · nothing stood out"
}
check("lastCheckupWeeksAgo") {
    CheckupWording.lastCheckupLine(date: day("2026-10-20"), overall: .worthDiscussing, now: now, calendar: utc)
        == "Last assessment 3 weeks ago · worth discussing with a doctor"
}
check("lastCheckupLongAgoShowsTheDate") {
    let line = CheckupWording.lastCheckupLine(date: day("2026-08-01"), overall: .couldntCheck, now: now, calendar: utc)
    return line.hasPrefix("Last assessment on ") && line.hasSuffix(" · couldn't check") && !line.contains("ago")
}
check("aClockSetBackNeverSaysNegativeDays") {
    // The last check-up is dated after "now" (the phone's clock was changed).
    CheckupWording.lastCheckupLine(date: day("2026-11-14"), overall: .typical, now: now, calendar: utc)
        == "Last assessment today · nothing stood out"
}
check("greetings") {
    CheckupWording.greeting(hour: 6) == "Good morning" && CheckupWording.greeting(hour: 12) == "Good afternoon"
        && CheckupWording.greeting(hour: 16) == "Good afternoon" && CheckupWording.greeting(hour: 17) == "Good evening"
        && CheckupWording.greeting(hour: 2) == "Good evening"
}

// MARK: - Range bars

func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

check("limitSitsAtItsPlaceOnEachBar") {
    close(RangeScale(.lovibond).limitFraction, 0.52) && close(RangeScale(.hyponychial).limitFraction, 0.6)
        && close(RangeScale(.depthRatio).limitFraction, 0.6)
}
check("valuesOutsideTheBarPinToItsEnds") {
    let s = RangeScale(.lovibond)
    return s.fraction(of: 120) == 0 && s.fraction(of: 230) == 1 && close(s.fraction(of: 175), 0.5)
}
check("biggerValueNeverSitsFurtherLeft") {
    SignKind.allCases.allSatisfy { kind in
        let s = RangeScale(kind)
        let step = (s.range.upperBound - s.range.lowerBound) / 60
        let fractions = (-5...65).map { s.fraction(of: s.range.lowerBound + Double($0) * step) }
        return zip(fractions, fractions.dropFirst()).allSatisfy { $0 <= $1 }
    }
}
check("closeToLimitZoneMatchesTheVerdictMargins") {
    // 176 +/- 3 degrees on 150...200, and 1.0 +/- 0.05 on 0.70...1.20; the
    // same margins ClubbingAssessment uses.
    let s = RangeScale(.lovibond)
    return close(s.nearStartFraction, 0.46) && close(s.nearEndFraction, 0.58)
        && close(RangeScale(.depthRatio).nearStartFraction, 0.50) && close(RangeScale(.depthRatio).nearEndFraction, 0.70)
}

// MARK: - Reminders

check("reminderLengthFollowsTheResult") {
    ReminderPlan.days(after: .typical) == 14 && ReminderPlan.days(after: .measureAgain) == 1
        && ReminderPlan.days(after: .worthDiscussing) == nil && ReminderPlan.days(after: .couldntCheck) == nil
}
var eastern = Calendar(identifier: .gregorian)
eastern.timeZone = TimeZone(identifier: "America/New_York")!
func local(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
    eastern.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
check("reminderInTwoWeeksAtSixPM") {
    ReminderPlan.fireDate(from: local(2026, 11, 12, 10, 42), days: 14, calendar: eastern) == local(2026, 11, 26, 18, 0)
}
check("reminderTomorrowAtSixPM") {
    ReminderPlan.fireDate(from: local(2026, 11, 12, 23, 30), days: 1, calendar: eastern) == local(2026, 11, 13, 18, 0)
}
check("reminderIsNeverInThePast") {
    // Same-day reminder asked after 6 PM moves to the next day.
    let now = local(2026, 11, 12, 20, 0)
    let fire = ReminderPlan.fireDate(from: now, days: 0, calendar: eastern)
    return fire > now && fire == local(2026, 11, 13, 18, 0)
}
check("reminderKeepsSixPMAcrossTheClockChange") {
    // Clocks go back on Nov 1, 2026: still 14 calendar days, still 6 PM.
    ReminderPlan.fireDate(from: local(2026, 10, 25, 10, 42), days: 14, calendar: eastern) == local(2026, 11, 8, 18, 0)
}
check("reminderButtonWording") {
    ReminderPlan.buttonTitle(days: 1) == "Remind me tomorrow" && ReminderPlan.buttonTitle(days: 14) == "Remind me in 2 weeks"
        && ReminderPlan.buttonTitle(days: 3) == "Remind me in 3 days"
}

// MARK: - Look setting

check("savedLooksStillLoad") {
    AppAppearance.from(stored: "classic") == .classic && AppAppearance.from(stored: "dark") == .dark
}
check("noSavedLookMeansAutomatic") {
    AppAppearance.from(stored: nil) == .automatic && AppAppearance.from(stored: "neon") == .automatic
}

// MARK: - Sources, uncertainty, next action, checks (design-review pass)

check("everyLimitNamesItsSource") {
    SignKind.allCases.allSatisfy { !$0.limitSource.short.isEmpty && $0.limitSource.url.hasPrefix("https://") }
        && SignKind.lovibond.limitSource.short == "JAMA 2001"
}
check("limitLabelCarriesTheSource") {
    SignKind.lovibond.limitLabel == "limit 176° · JAMA 2001" && SignKind.depthRatio.limitLabel == "limit 1.0 · JAMA 2001"
}
check("healthyAveragesNameTheirStudies") {
    Source.bentley1976.url == "https://pubmed.ncbi.nlm.nih.gov/73793/"
        && Source.myersFarquhar2001.url == "https://pubmed.ncbi.nlm.nih.gov/11466101/"
        && Source.all.allSatisfy { $0.url.hasPrefix("https://") && !$0.citation.isEmpty }
}
check("headlineCarriesItsRepeatRange") {
    SignKind.lovibond.withUncertainty(172.2) == "172.2° ± 3°" && SignKind.hyponychial.withUncertainty(179.6) == "179.6° ± 4°"
        && SignKind.depthRatio.withUncertainty(1.0) == "1.00 ± 0.06"
}
check("nextActionFollowsTheResult") {
    NextAction(after: .typical) == .remind(days: 14) && NextAction(after: .measureAgain) == .assessAgain
        && NextAction(after: .worthDiscussing) == .shareWithDoctor && NextAction(after: .couldntCheck) == .assessAgain
}
func checked(_ sharpness: Double) -> FingerSigns {
    var r = reading(166, 179, 0.84)
    r.quality = ReadingQuality(sharpness: sharpness, backgroundContrast: 31, dipFlexion: -3, pipFlexion: 0.5,
                               knuckleSpread: 0.2, outline: "crop", jointsFromHandPose: true, handPoseConfidence: 0.8)
    return r
}
check("checksSummaryCountsEachCheckOnce") {
    let s = CheckSummary(readings: [checked(0.31), checked(0.28), checked(0.35)])
    return s.rows.count == 4 && s.passedCount == 4 && s.badge == "4 of 4 checks passed"
}
check("aFailedCheckShowsInTheBadge") {
    let s = CheckSummary(readings: [checked(0.31), checked(0.05)])
    return s.passedCount == 3 && s.badge == "3 of 4 checks passed" && s.rows.first { $0.id == "sharp" }?.failed == 1
}
check("checksExplainTheirNumbers") {
    // The weakest reading is the one shown against the threshold.
    let detail = CheckSummary(readings: [checked(0.31), checked(0.28)]).rows.first { $0.id == "sharp" }?.detail ?? ""
    return detail == "lowest sharpness 0.28 · needs 0.15 or more"
}
check("oldResultsHaveNoChecks") {
    let s = CheckSummary(readings: [reading(166, 179, 0.84)])
    return s.rows.isEmpty && s.badge == nil
}

// MARK: - Minimal Home and History wording

check("statusLineForANewUser") {
    CheckupWording.statusLine(hand: nil, overall: nil, date: nil, now: now, calendar: utc) == "No assessments yet"
}
check("statusLineSaysFingerStateAndWhen") {
    CheckupWording.statusLine(hand: .right, overall: .typical, date: day("2026-11-10"), now: now, calendar: utc)
        == "Right index · Typical · assessed 2 days ago"
}
check("statusLineToday") {
    CheckupWording.statusLine(hand: .left, overall: .worthDiscussing, date: day("2026-11-12"), now: now, calendar: utc)
        == "Left index · Worth discussing · assessed today"
}
check("comparisonNamesBothValuesAndTheEarlierDate") {
    CheckupWording.comparison(.lovibond, latest: 166.8, previous: 168.1, previousDate: day("2026-11-05"), calendar: utc)
        == "Latest 166.8° · previous 168.1° (Nov 5)"
}
check("smallChangeIsCalledNormal") {
    CheckupWording.changeNote(.lovibond, latest: 166.8, previous: 168.1)
        == "Within the usual day-to-day range (± 3°)."
}
check("bigChangeAsksForAnotherAssessmentNotADiagnosis") {
    let note = CheckupWording.changeNote(.lovibond, latest: 166.8, previous: 174.6)
    return note == "More than the usual day-to-day range (± 3°). Assess again with your finger held straight to check it."
        && !note.contains("worse") && !note.contains("better")
}

// MARK: - Provenance: what made a result

check("provenanceRecordsTheLimitsAndMarginsInForce") {
    let p = Provenance.current(app: "2.0 (1)")
    return p.method == CheckupReport.clubbingAnalyzerVersion && p.spec == Provenance.specVersion
        && p.limits == ["profile": 176, "hyponychial": 192, "depthRatio": 1.0]
        && p.margins == ["profile": 3, "hyponychial": 3, "depthRatio": 0.05]
        && p.limitsSource == "JAMA 2001" && p.app == "2.0 (1)"
}
check("newResultsAreSavedWithTheirProvenance") {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nv-provenance-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("History.json")
    ScanHistory(url: url).add(readings: [reading(166, 179, 0.84)], hand: .right)
    let saved = ScanHistory(url: url).sessions.first
    return saved?.provenance?.method == 1 && saved?.provenance?.spec == Provenance.specVersion && saved?.methodVersion == 1
}
check("resultsSavedBeforeProvenanceLoadAsMethodOne") {
    let s = ScanHistory.decode(Data(oldHistory.utf8))
    return s.count == 1 && s[0].provenance == nil && s[0].methodVersion == 1
}
check("anUnreadableProvenanceRecordDoesntCostTheResult") {
    let odd = oldHistory.replacingOccurrences(of: #""hand":"right","#, with: #""hand":"right","provenance":{"method":"two"},"#)
    let s = ScanHistory.decode(Data(odd.utf8))
    return s.count == 1 && s[0].provenance == nil && s[0].readings.count == 1
}
check("resultsFromDifferentMethodVersionsArentCompared") {
    let note = CheckupWording.changeNote(.lovibond, latest: 166.8, previous: 174.6, sameMethod: false)
    return note.contains("different versions") && !note.contains("day-to-day")
}
check("provenanceSummaryNamesMethodSpecAndSource") {
    Provenance.current().summary == "Method 1 · spec \(Provenance.specVersion) · limits: JAMA 2001"
}

// MARK: - The measurement spec's rules, at their edges
// (docs/accuracy/measurement-spec.md)

check("specAValueExactlyAtItsLimitIsNotAbove") {
    SignKind.lovibond.status(of: 176) == .nearThreshold
        && ClubbingAssessment(readings: [reading(176, 192, 1.0)]).aboveCount == 0
}
check("specTheMeasureAgainBandIsThreeDegreesEitherSide") {
    SignKind.lovibond.status(of: 172.9) == .typical && SignKind.lovibond.status(of: 173) == .nearThreshold
        && SignKind.lovibond.status(of: 179) == .nearThreshold && SignKind.lovibond.status(of: 179.1) == .above
        && SignKind.hyponychial.status(of: 188.9) == .typical && SignKind.hyponychial.status(of: 195.1) == .above
        && SignKind.depthRatio.status(of: 0.949) == .typical && SignKind.depthRatio.status(of: 0.95) == .nearThreshold
        && SignKind.depthRatio.status(of: 1.05) == .nearThreshold && SignKind.depthRatio.status(of: 1.051) == .above
}
check("specOneSignPastItsLimitIsMeasureAgainNotAFlag") {
    ClubbingAssessment(readings: [reading(181, 180, 0.85)]).verdict == .measureAgain
}
check("specTwoSignsPastTheirLimitsAreWorthDiscussing") {
    ClubbingAssessment(readings: [reading(181, 196, 0.85)]).verdict == .worthDiscussing
        && ClubbingAssessment(readings: [reading(166, 196, 1.05)]).verdict == .worthDiscussing
}
check("specTheWiderRatioMarginLeavesHealthyRatiosAlone") {
    // The highest healthy ratio in our photos is 0.89; healthy fingers
    // average about 0.83. Neither comes near the 0.95 start of the band.
    SignKind.depthRatio.status(of: 0.89) == .typical
        && ClubbingAssessment(readings: [reading(174, 180, 0.89)]).verdict == .typical
}
check("specARatioJustOverTheLimitStillCountsAsAbove") {
    // The band only decides "close"; 1.02 is still past the limit for 2 of 3.
    ClubbingAssessment(readings: [reading(181, 180, 1.02)]).verdict == .worthDiscussing
}
check("specOneSignNearItsLimitAloneIsTypical") {
    ClubbingAssessment(readings: [reading(174, 180, 0.85)]).verdict == .typical
}
check("specTwoSignsNearTheirLimitsAreMeasureAgain") {
    ClubbingAssessment(readings: [reading(174, 190, 0.85)]).verdict == .measureAgain
}
check("specThreeReadingsUseTheMiddleValueOfEachSign") {
    let a = ClubbingAssessment(readings: [reading(160, 181, 0.90), reading(170, 175, 0.80), reading(165, 190, 0.85)])
    return a.values[.lovibond] == 165 && a.values[.hyponychial] == 181 && a.values[.depthRatio] == 0.85
        && a.readingCounts[.lovibond] == 3
}
check("specFewerThanThreeReadingsUseTheLatest") {
    let a = ClubbingAssessment(readings: [reading(160, 181, 0.90), reading(170, 175, 0.80)])
    return a.values[.lovibond] == 170 && a.readingCounts[.lovibond] == 1
}
check("specAnEvenNumberOfReadingsAveragesTheTwoMiddleOnes") {
    ClubbingAssessment.median([160, 170, 166, 168]) == 167
}
check("specImplausibleReadingsAreLeftOut") {
    let a = ClubbingAssessment(readings: [reading(305.7, 100, 2.0)])
    return a.values.isEmpty && CheckupReport(readings: [reading(305.7, 100, 2.0)]).overall == .couldntCheck
}
check("specOneBadReadingCantMoveTheMiddleValuePastALimit") {
    // Two typical readings and one wild one: the result stays typical.
    ClubbingAssessment(readings: [reading(166, 179, 0.84), reading(199, 205, 1.2), reading(167, 180, 0.85)]).verdict == .typical
}
check("specTheOutsideAngleOfAStraightEdgeIs180") {
    let angle = AngleAnalyzer.outsideAngle(nailPoint: CGPoint(x: 0, y: 0), cuticle: CGPoint(x: 0, y: 10),
                                           skinPoint: CGPoint(x: 0, y: 20)) { _ in nil }
    return angle.map { abs($0 - 180) < 1e-9 } ?? false
}
check("specADipReadsBelow180AndABulgeAbove") {
    // The finger is to the left of this edge (x < 0 is inside). The cuticle
    // sits 1 unit into the finger: a dip. Mirrored, it bulges outward.
    let inside: (CGPoint) -> Bool? = { $0.x < 0 }
    let dip = AngleAnalyzer.outsideAngle(nailPoint: CGPoint(x: 0, y: 0), cuticle: CGPoint(x: -1, y: 10),
                                         skinPoint: CGPoint(x: 0, y: 20), isInsideFinger: { $0.x < -1.0001 ? true : inside($0) })
    let bulge = AngleAnalyzer.outsideAngle(nailPoint: CGPoint(x: 0, y: 0), cuticle: CGPoint(x: 1, y: 10),
                                           skinPoint: CGPoint(x: 0, y: 20), isInsideFinger: { $0.x < 1 })
    guard let dip, let bulge else { return false }
    return dip < 180 && bulge > 180 && abs((180 - dip) - (bulge - 180)) < 1e-6
}
check("specTheAngleIsInDegreesNotRadians") {
    // A right-angle corner seen from outside a convex shape reads 270.
    let angle = AngleAnalyzer.outsideAngle(nailPoint: CGPoint(x: 0, y: 0), cuticle: CGPoint(x: 10, y: 0),
                                           skinPoint: CGPoint(x: 10, y: 10)) { $0.x < 10 && $0.y > 0 }
    return angle.map { abs($0 - 270) < 1e-6 } ?? false
}
check("specAHealthyAverageSitsAtTheFiftiethPercentile") {
    guard let p = PublishedNorms.percentile(.lovibond, 168.3), let z = PublishedNorms.z(.hyponychial, 178.87) else { return false }
    return abs(p - 50) < 1e-9 && abs(z) < 1e-12 && PublishedNorms.percentile(.depthRatio, 0.85) == nil
}
check("specTheIndexIsTheAverageOfTheTwoZScores") {
    // One SD above on both angles is +1; the depth ratio never counts.
    guard let i = PublishedNorms.index([.lovibond: 168.3 + 3.6, .hyponychial: 178.87 + 4.70, .depthRatio: 2.0]) else { return false }
    return abs(i - 1) < 1e-9
}
check("specDisplayRoundingNeverChangesTheStoredValue") {
    let a = ClubbingAssessment(readings: [reading(175.96, 191.96, 0.996)])
    return a.values[.lovibond] == 175.96 && SignKind.lovibond.formatted(175.96) == "176.0°"
        && a.aboveCount == 0 && SignKind.depthRatio.formatted(0.996) == "1.00"
}

// MARK: - Cuticle check (docs/accuracy/2026-11-27-cuticle-check-criteria.md)

/// A drawn finger pointing up, nail on the right, from a nail-side height
/// profile (% of the DIP-to-apex reach, every 0.025 of it from 0.30 to
/// 0.80), smoothed between points; the tip is rounded off above 0.80.
func drawnFinger(_ heights: [Double], reach: CGFloat = 420) -> (contour: [CGPoint], tip: CGPoint, dip: CGPoint) {
    let cx: CGFloat = 540, dipY: CGFloat = 1300
    func y(_ share: Double) -> CGFloat { dipY - CGFloat(share) * reach }
    func h(_ share: Double) -> CGFloat {
        if share <= 0.30 { return CGFloat(heights[0] + (0.30 - share) * 2) * reach / 100 }
        if share >= 0.80 {
            let t = min(1, (share - 0.80) / 0.20)
            return CGFloat(heights.last!) * reach / 100 * CGFloat((1 - t * t).squareRoot())
        }
        let f = (share - 0.30) / 0.025, i = min(heights.count - 2, Int(f)), w = (1 - cos((f - Double(i)) * .pi)) / 2
        return CGFloat(heights[i] * (1 - w) + heights[i + 1] * w) * reach / 100
    }
    var nail: [CGPoint] = [], pad: [CGPoint] = []
    for i in 0...560 { let share = -0.4 + Double(i) * 0.0025; nail.append(CGPoint(x: cx + h(share), y: y(share))) }
    for i in 0...560 {
        let share = 1.0 - Double(i) * 0.0025, base: CGFloat = 0.17 * reach
        let r = share >= 0.80 ? base * CGFloat(max(0, 1 - pow((share - 0.80) / 0.20, 2)).squareRoot()) : base
        pad.append(CGPoint(x: cx - r, y: y(share)))
    }
    return (nail + pad, CGPoint(x: cx, y: y(0.93)), CGPoint(x: cx, y: dipY))
}

/// A drawn finger with a straight nail plate and a straight skin fold
/// meeting at a known outside angle (as in Tools/angle-harness).
func straightFinger(_ outside: Double) -> [Double] {
    // Nail plate flat at 10% from 0.55 up; skin rising toward the knuckle
    // at the slope that makes the outside angle at the 0.55 cuticle.
    let slope = tan((180 - outside) * .pi / 180)
    return (0...20).map { i in
        let share = 0.30 + Double(i) * 0.025
        return share >= 0.55 ? 10 : 10 + (0.55 - share) * 100 * slope
    }
}

/// The app's reading and the check, on a drawn finger.
func checkDrawn(_ heights: [Double]) -> (reading: Double?, check: CuticleCheck?) {
    let f = drawnFinger(heights)
    let silhouette = DetectedSilhouette(boundingBox: .zero, contourPoints: f.contour, imageSize: CGSize(width: 1080, height: 1920))
    guard let result = AngleAnalyzer().analyze(silhouette, dipHint: f.dip, tipHint: f.tip),
          let frame = FingerSignsAnalyzer.FingerFrame(tip: f.tip, dip: f.dip),
          let marker = result.candidates.first(where: { frame.across($0.inflectionPoint) > 0 }) else { return (nil, nil) }
    return (marker.angleDegrees, CuticleCheck.measure(contour: f.contour, tip: f.tip, dip: f.dip, nailOnPlus: true,
                                                      reading: marker.angleDegrees))
}

// The outline of the Oct 20, 2026 failure, drawn: skin falling steeply
// into the cuticle with a small step in it, then a gently rising nail.
let ledgeShape = [16.0, 15.9, 16.1, 16.2, 15.7, 14.2, 14.0, 15.0, 11.8, 10.8, 10.2, 9.8, 10.4, 10.6, 10.8, 10.9, 11.1, 11.3, 11.4, 11.6, 11.2]
// The same finger with the step smoothed away.
let smoothShape = [16.0, 15.9, 16.1, 16.0, 15.6, 15.0, 14.2, 13.3, 12.3, 11.3, 10.6, 10.0, 10.4, 10.6, 10.8, 10.9, 11.1, 11.3, 11.4, 11.6, 11.2]

check("cuticleCheckRejectsAFingerShapedLikeTheOct20Failure") {
    // Rule 4: the angle code reads the shoulder; the check refuses it.
    let (reading, check) = checkDrawn(ledgeShape)
    guard let reading, let check else { return false }
    return reading > 170 && check.deepest < 155 && !check.passed
}
check("cuticleCheckPassesTheSameFingerWithoutTheLedge") {
    let (reading, check) = checkDrawn(smoothShape)
    guard let reading, let check else { return false }
    return reading < 160 && check.passed
}
check("cuticleCheckPassesNormalDrawnFingers") {
    // Rule 5: straight nail and skin at 150-175 degrees.
    [150.0, 160, 170, 175].allSatisfy { angle in
        let (reading, check) = checkDrawn(straightFinger(angle))
        guard let reading, let check else { return false }
        return abs(reading - angle) < 1.5 && check.passed
    }
}
check("cuticleCheckNeverRunsOnReadingsWithNoDip") {
    // Rule 6: 180 or more keeps the "no dip" path.
    let f = drawnFinger(smoothShape)
    return CuticleCheck.measure(contour: f.contour, tip: f.tip, dip: f.dip, nailOnPlus: true, reading: 180) == nil
        && CuticleCheck.measure(contour: f.contour, tip: f.tip, dip: f.dip, nailOnPlus: true, reading: 199.5) == nil
}
check("separateDipsNeedDistanceDepthAndARiseBetween") {
    func curve(_ points: [(Int, Double)], count: Int = 60, base: Double = 182) -> [Double?] {
        (0..<count).map { i in points.reduce(base) { v, p in min(v, p.1 + Double(abs(i - p.0)) * 1.5) } }
    }
    let one = curve([(30, 165)])
    let two = curve([(15, 170), (45, 171)])
    let close = curve([(28, 170), (32, 171)])
    let shallow = curve([(15, 178), (45, 179)])
    return !CuticleCheck.hasSeparateDips(one, samplesApart: 10) && CuticleCheck.hasSeparateDips(two, samplesApart: 10)
        && !CuticleCheck.hasSeparateDips(close, samplesApart: 10) && !CuticleCheck.hasSeparateDips(shallow, samplesApart: 10)
}
check("theQualityRecordKeepsTheCuticleCheck") {
    var q = ReadingQuality()
    q.cuticleGap = 1.2
    var bad = q
    bad.cuticleGap = 6
    var twoDips = q
    twoDips.separateDips = true
    var r = reading(166, 179, 0.84)
    r.quality = q
    let row = CheckSummary(readings: [r]).rows.first { $0.id == "clearCuticle" }
    return q.passed(.clearCuticle) == true && bad.passed(.clearCuticle) == false && twoDips.passed(.clearCuticle) == false
        && ReadingQuality().passed(.clearCuticle) == nil
        && row?.detail == "reading at most 1.2° above the deepest point · needs 5° or less"
}
check("qualityRecordsSavedBeforeTheCuticleCheckStillLoad") {
    let old = #"{"sharpness":0.4,"backgroundContrast":31,"dipFlexion":-3,"pipFlexion":0.5,"knuckleSpread":0.12,"outline":"crop"}"#
    guard let q = try? JSONDecoder().decode(ReadingQuality.self, from: Data(old.utf8)) else { return false }
    return q.cuticleGap == nil && q.passed(.clearCuticle) == nil && q.passed(.sharp) == true
}

// MARK: - Summary: time ranges, highlights, the sign catalog

func assessment(_ date: Date, _ profile: Double, method: Int? = nil, quality: ReadingQuality? = nil) -> ScanSession {
    var r = reading(profile, 179, 0.84)
    r.quality = quality
    var s = ScanSession(date: date, hand: "right", readings: [StoredReading(r), StoredReading(r), StoredReading(r)])
    if let method { s.provenance = Provenance(method: method, spec: "x", limits: [:], margins: [:], limitsSource: "x", aggregation: "x") }
    return s
}

check("timeRangesKeepOnlyTheirSpan") {
    let sessions = [assessment(day("2025-12-01"), 166), assessment(day("2026-06-01"), 167),
                    assessment(day("2026-10-20"), 168), assessment(day("2026-11-10"), 169)]
    // "Today" is Nov 12: the last month starts Oct 12, six months May 12.
    return TrendRange.month.filter(sessions, now: now, calendar: utc).count == 2
        && TrendRange.sixMonths.filter(sessions, now: now, calendar: utc).count == 3
        && TrendRange.year.filter(sessions, now: now, calendar: utc).count == 4
        && TrendRange.allCases.map(\.label) == ["1M", "6M", "1Y"]
}
check("aTrendNeedsThreeAssessments") {
    SummaryHighlights.trend(.lovibond, sessions: [assessment(day("2026-11-01"), 166), assessment(day("2026-11-08"), 167)]) == nil
}
check("aSmallChangeIsInLineWithTheUsualRange") {
    let t = SummaryHighlights.trend(.lovibond, sessions: [assessment(day("2026-10-01"), 166), assessment(day("2026-10-15"), 168),
                                                          assessment(day("2026-11-01"), 168.5)])
    return t?.sentence == "Your nail angle is in line with your usual range." && t?.average == 167 && t?.earlier == 2
}
check("aBigChangeAsksForAnotherAssessmentNotADiagnosis") {
    let up = SummaryHighlights.trend(.lovibond, sessions: [assessment(day("2026-10-01"), 166), assessment(day("2026-10-15"), 167),
                                                           assessment(day("2026-11-01"), 173)])
    let down = SummaryHighlights.trend(.lovibond, sessions: [assessment(day("2026-10-01"), 168), assessment(day("2026-10-15"), 169),
                                                             assessment(day("2026-11-01"), 162)])
    return up?.sentence == "Your latest nail angle is higher than your usual range. Assess again with your finger held straight to check it."
        && down?.sentence.hasPrefix("Your latest nail angle is lower") == true
        && !(up?.sentence.contains("worse") ?? true) && !(up?.sentence.contains("better") ?? true)
}
check("aTrendNeverMixesMethodVersions") {
    // Two earlier results by an older method don't count toward the average.
    SummaryHighlights.trend(.lovibond, sessions: [assessment(day("2026-10-01"), 166, method: 0), assessment(day("2026-10-15"), 167, method: 0),
                                                  assessment(day("2026-11-01"), 168)]) == nil
}
check("checksHighlightSaysAllPassedOrNamesTheFix") {
    let good = ReadingQuality(sharpness: 0.5, backgroundContrast: 30, dipFlexion: -3, pipFlexion: 0, knuckleSpread: 0.1)
    var blurry = good
    blurry.sharpness = 0.1
    let all = SummaryHighlights.checks([assessment(day("2026-11-01"), 166, quality: good), assessment(day("2026-11-08"), 167, quality: good)])
    let one = SummaryHighlights.checks([assessment(day("2026-11-01"), 166, quality: good), assessment(day("2026-11-08"), 167, quality: blurry)])
    return all == SummaryHighlights.Checks(sentence: "All checks passed in your last 2 assessments.", allPassed: true)
        && one?.allPassed == false && one?.sentence == "Sharp photo didn't pass on 3 of your recent photos. Hold the phone a little farther from your finger and keep still."
        && SummaryHighlights.checks([assessment(day("2026-11-01"), 166)]) == nil
}
check("nextAssessmentNamesTheReminderOrInvitesOne") {
    SummaryHighlights.nextAssessment(reminder: day("2026-12-10"), calendar: utc) == "Your next assessment reminder is on Thu, Dec 10."
        && SummaryHighlights.nextAssessment(reminder: nil).hasPrefix("Assessing every few weeks")
}
check("everySignHasASymbolSummaryAndAbout") {
    NailSign.allCases.allSatisfy { !$0.symbol.isEmpty && !$0.summary.isEmpty && $0.about.count > 80 && !$0.statusDetail.isEmpty }
}
check("onlySwitchedOnSignsSayMeasured") {
    NailSign.clubbing.status == .measured && NailSign.pallor.status == .inTesting && NailSign.schamroth.status == .beta
        && NailSign.allCases.filter { $0.status == .measured }.count == SignAvailability.enabled.count
}
check("signTextAvoidsDiagnosisAndFirsts") {
    NailSign.allCases.allSatisfy { s in
        let t = (s.about + s.summary + s.statusDetail).lowercased()
        return !t.contains("diagnos") && !t.contains("first") && !t.contains("you have")
    }
}

// MARK: - Nail appearance: a line too short to read gets no verdict

/// A 200 x 200 test nail: pale (whitish pink) from the bottom up to row
/// `bandFrom`, a redder band above it. The nail runs bottom (base) to top.
func testNail(bandFrom: Int) -> RGBAImage {
    let size = 200
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // CGContext's origin is bottom-left: y < size - bandFrom is the pale part.
    ctx.setFillColor(red: 0.93, green: 0.86, blue: 0.84, alpha: 1)
    ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    ctx.setFillColor(red: 0.85, green: 0.55, blue: 0.58, alpha: 1)
    ctx.fill(CGRect(x: 0, y: size - bandFrom, width: size, height: bandFrom))
    return RGBAImage(ctx.makeImage()!)!
}
check("nailLineTooShortGetsNoVerdict") {
    // The device case: two taps almost together near the base.
    let nail = testNail(bandFrom: 60)
    return NailColorAnalyzer.readNail(nail, from: CGPoint(x: 100, y: 180), to: CGPoint(x: 100, y: 164)).kind == .tooShort
}
check("nailLineLongEnoughIsRead") {
    let nail = testNail(bandFrom: 60)
    let even = NailColorAnalyzer.readNail(nail, from: CGPoint(x: 100, y: 190), to: CGPoint(x: 100, y: 130)).kind
    let banded = NailColorAnalyzer.readNail(nail, from: CGPoint(x: 100, y: 180), to: CGPoint(x: 100, y: 40))
    return even == .even && banded.kind == .paleWithBand && abs((banded.bandShare ?? 0) - 20.0 / 140) < 0.06
}

print(failures == 0 ? "signs-harness: all checks passed" : "signs-harness: \(failures) check(s) FAILED")
exit(failures == 0 ? 0 : 1)
