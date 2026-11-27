//
//  SummaryView.swift
//  NailVitals
//
//  The Summary tab, laid out like the Health app's Summary: a large title,
//  the one action (start an assessment), a card per sign the app measures,
//  then Highlights: sentences worked out from your numbers by fixed rules
//  (SummaryHighlights), never written by an AI. Settings sit behind the
//  person button at the top.
//

import SwiftUI

struct SummaryView: View {
    @ObservedObject var history: ScanHistory
    /// The start button zooms open into the camera.
    var transition: Namespace.ID? = nil
    let onStartScan: () -> Void
    /// Scans a printed model finger on a stand (no hand to detect).
    var onStartModelScan: () -> Void = {}

    @AppStorage("measuredHand") private var hand: MeasuredHand = .right
    @ObservedObject private var reminder = CheckupReminder.shared
    @State private var showSettings = false
    /// Where the dial's dot is; it sweeps to the latest result once.
    @State private var shownAngle = ResultGauge.minAngle
    @State private var sweptTo: UUID?
    @Namespace private var cards
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.splashFinished) private var splashFinished

    /// The finger you measure, oldest first.
    private var sameFinger: [ScanSession] { history.sessions.filter { $0.hand == hand.rawValue } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.component) {
                    startCard.arrives(0)
                    if history.sessions.isEmpty {
                        firstTime.arrives(1)
                    } else {
                        yourSigns.arrives(1)
                        highlights.arrives(2)
                        NavigationLink(value: AppRoute.allAssessments) {
                            LinkRow(symbol: "list.bullet.rectangle", title: "All assessments")
                                .glassCard(cornerRadius: 20)
                        }
                        .buttonStyle(.pressableCard)
                        .arrives(3)
                    }
                    footer.arrives(4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, Spacing.component)
            }
            .background(AppBackground())
            .navigationTitle("Summary")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "person.crop.circle")
                            .font(.title3)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: AppRoute.self) { RouteDestination(route: $0, history: history, zoomFrom: cards) }
            .sheet(isPresented: $showSettings) {
                SettingsView(history: history, onStartModelScan: onStartModelScan)
            }
        }
    }

    // MARK: - Start

    private var startCard: some View {
        VStack(spacing: Spacing.tight) {
            Button(action: onStartScan) {
                Label("Start assessment", systemImage: "viewfinder")
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, Spacing.normal)
                    .foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .contentShape(.rect)
            }
            .buttonStyle(.pressableCard)
            .modifier(ScanTransitionSource(namespace: transition))
            .accessibilityHint("3 guided side photos of your \(hand.label.lowercased()) index finger")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    Text("3 side photos · about a minute ·")
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize()
                    fingerMenu.fixedSize()
                }
                VStack(spacing: 4) {
                    Text("3 side photos · about a minute")
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                    fingerMenu
                }
            }
            .font(.footnote)
        }
        .padding(.top, Spacing.tight)
    }

    private var fingerMenu: some View {
        Menu {
            Picker("Finger", selection: $hand) {
                ForEach(MeasuredHand.allCases, id: \.self) { Text("\($0.label) index").tag($0) }
            }
        } label: {
            HStack(spacing: 2) {
                Text("\(hand.label) index")
                Image(systemName: "chevron.down").font(.caption.weight(.semibold))
            }
            .foregroundStyle(Theme.accent)
        }
        .accessibilityLabel("Finger to measure: \(hand.label) index")
    }

    // MARK: - Your signs

    private var yourSigns: some View {
        VStack(alignment: .leading, spacing: Spacing.tight) {
            Text("Your signs")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            if let latest = sameFinger.last {
                clubbingCard(latest)
            } else {
                SummaryCard(symbol: NailSign.clubbing.symbol, title: NailSign.clubbing.title,
                            tint: Theme.category(.shape), note: "No assessments of your \(hand.label.lowercased()) index finger yet.",
                            opens: false)
            }
            ForEach(NailSign.allCases.filter { $0 != .clubbing && SignAvailability.enabled.contains($0) }, id: \.self) { sign in
                NavigationLink(value: AppRoute.sign(sign)) {
                    SummaryCard(symbol: sign.symbol, title: sign.title, tint: Theme.category(sign.group), note: sign.summary)
                }
                .buttonStyle(.pressableCard)
            }
        }
    }

    /// Clubbing, the featured card: the dial sweeps to the latest nail
    /// angle and the number counts with it; it zooms open into the page.
    private func clubbingCard(_ latest: ScanSession) -> some View {
        let report = latest.report
        let angle = report.assessment.values[.lovibond]
        let state = report.overall
        return NavigationLink(value: AppRoute.sign(.clubbing)) {
            VStack(alignment: .leading, spacing: Spacing.tight) {
                CardLabel(symbol: NailSign.clubbing.symbol, title: NailSign.clubbing.title, tint: Theme.category(.shape),
                          date: ReportCardView.dayText(latest.date))
                if let angle {
                    ResultGauge(angle: shownAngle, uncertainty: report.noDip ? 0 : (Repeatability.range95[.lovibond] ?? 0))
                        .frame(width: 260, height: 156)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                        .onAppear { sweep(to: angle, for: latest.id) }
                        .onChange(of: latest.id) { sweep(to: angle, for: latest.id) }
                        .onChange(of: splashFinished) { sweep(to: angle, for: latest.id) }
                }
                // One line when it fits; stacked at very large text.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        value(report: report, angle: angle).fixedSize()
                        unitText.fixedSize()
                        Spacer(minLength: 8)
                        stateLabel(state).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        value(report: report, angle: angle)
                        unitText
                        stateLabel(state)
                    }
                }
            }
            .padding(Spacing.normal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .glassCard(cornerRadius: 20)
        }
        .buttonStyle(.pressableCard)
        .matchedTransitionSource(id: AppRoute.sign(.clubbing), in: cards)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clubbing, \(ReportCardView.dayText(latest.date)). Nail angle \(report.noDip ? "180 degrees or more" : angle.map { SignKind.lovibond.formatted($0) } ?? "not measured"), \(state.label).")
        .accessibilityHint("Opens your clubbing trend")
    }

    @ViewBuilder
    private func value(report: CheckupReport, angle: Double?) -> some View {
        Group {
            if report.noDip {
                Text("≥180°")
            } else if angle != nil {
                RollingNumber(value: shownAngle) { SignKind.lovibond.formatted($0) }
            } else {
                Text("—")
            }
        }
        .font(.system(.largeTitle, design: .rounded).weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(Theme.text)
    }

    private var unitText: some View {
        Text("nail angle")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.secondaryText)
    }

    private func stateLabel(_ state: SignState) -> some View {
        Label(state.label, systemImage: state.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(state.color)
    }

    /// Sweeps the dial from its low end to a result, once per result, after
    /// the launch splash has gone so it's seen.
    private func sweep(to angle: Double, for id: UUID) {
        guard sweptTo != id, splashFinished else { return }
        sweptTo = id
        guard !reduceMotion else { shownAngle = angle; return }
        shownAngle = ResultGauge.minAngle
        withAnimation(Motion.hero.delay(0.35)) { shownAngle = angle }
    }

    // MARK: - Highlights

    @ViewBuilder
    private var highlights: some View {
        let trend = SummaryHighlights.trend(.lovibond, sessions: sameFinger)
        let checks = SummaryHighlights.checks(sameFinger)
        VStack(alignment: .leading, spacing: Spacing.tight) {
            Text("Highlights")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            if let trend {
                HighlightCard(symbol: "chart.dots.scatter", title: "Nail angle", tint: Theme.category(.shape),
                              sentence: trend.sentence,
                              latest: ("Latest", SignKind.lovibond.formatted(trend.latest)),
                              average: ("Your average", SignKind.lovibond.formatted(trend.average))) {
                    Text("Average of your \(trend.earlier) assessments before the latest. Differences of a few degrees are normal.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HighlightCard(symbol: "chart.dots.scatter", title: "Nail angle", tint: Theme.category(.shape),
                              sentence: "After 3 assessments of the same finger, this shows how your latest compares with your usual range.")
            }
            if let checks {
                HighlightCard(symbol: "checkmark.seal", title: "Measurement checks", tint: Theme.accent, sentence: checks.sentence)
            }
            HighlightCard(symbol: "bell", title: "Next assessment", tint: Theme.accent,
                          sentence: SummaryHighlights.nextAssessment(reminder: reminder.scheduledDate)) {
                if reminder.scheduledDate == nil, let state = sameFinger.last?.report.overall,
                   let days = ReminderPlan.days(after: state) {
                    Button { reminder.schedule(days: days) } label: {
                        Label(ReminderPlan.buttonTitle(days: days), systemImage: "bell")
                    }
                    .buttonStyle(.primaryAction)
                    if reminder.permissionDenied {
                        Text("Notifications are off for Nail Vitals. Turn them on in Settings.")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
            }
        }
    }

    // MARK: - First time

    private var firstTime: some View {
        VStack(spacing: Spacing.normal) {
            ZStack {
                FingerProfileShape()
                    .stroke(Theme.text, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                LovibondAngleMark()
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
            .frame(width: 96, height: 170)
            .accessibilityHidden(true)
            HighlightCard(symbol: "sparkles", title: "Your first assessment", tint: Theme.accent,
                          sentence: "Point your index finger up, side-on to the camera. The photo takes itself, three times, and you get a result card.")
        }
        .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Label("Photos never leave this phone", systemImage: "lock.fill")
                .font(.footnote.weight(.medium))
            Text("A screening aid, not a diagnosis.")
                .font(.footnote)
        }
        .foregroundStyle(Theme.secondaryText)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
