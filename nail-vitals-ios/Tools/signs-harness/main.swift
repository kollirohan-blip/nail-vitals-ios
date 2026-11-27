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
    return clubbing.lines.count == 4 && clubbing.lines[0].label == "Healthy photos measured"
        && clubbing.lines[0].value == "81, none flagged" && clubbing.note?.isEmpty == false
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

print(failures == 0 ? "signs-harness: all checks passed" : "signs-harness: \(failures) check(s) FAILED")
exit(failures == 0 ? 0 : 1)
