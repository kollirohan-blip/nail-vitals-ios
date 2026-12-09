//
//  SignOverviewView.swift
//  NailVitals
//
//  A sign's own page, opened from Summary or Browse, laid out like the
//  Health app's detail pages (Walking Steadiness): a 1M / 6M / 1Y picker,
//  the latest result in large type, the trend for the finger you measure,
//  the latest assessment, what the sign is, what we've tested so far and
//  the sources, then the assessments themselves. A sign that isn't
//  measured yet shows what it is and where it stands, and the beta tests
//  open from here.
//

import SwiftUI

struct SignOverviewView: View {
    let sign: NailSign
    @ObservedObject var history: ScanHistory

    @AppStorage("measuredHand") private var hand: MeasuredHand = .right
    @State private var range: TrendRange = .sixMonths
    @State private var kind: SignKind = .lovibond
    @State private var showNailCheck = false
    @State private var showSchamroth = false
    @Environment(\.startAssessment) private var startAssessment

    /// The finger you measure, oldest first.
    private var sameFinger: [ScanSession] { history.sessions.filter { $0.hand == hand.rawValue } }
    private var inRange: [ScanSession] { range.filter(sameFinger) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.component) {
                if sign == .clubbing {
                    clubbing
                } else {
                    notMeasured
                }
                SafetyNote()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, Spacing.tight)
        }
        .background(AppBackground())
        .navigationTitle(sign.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if sign == .clubbing {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Finger", selection: $hand) {
                            ForEach(MeasuredHand.allCases, id: \.self) { Text("\($0.label) index").tag($0) }
                        }
                    } label: {
                        Label("\(hand.label) index", systemImage: "hand.point.up.left")
                    }
                    .accessibilityLabel("Finger: \(hand.label) index")
                }
            }
        }
        .fullScreenCover(isPresented: $showNailCheck) { NailCheckView().dynamicTypeSize(...DynamicTypeSize.accessibility1) }
        .fullScreenCover(isPresented: $showSchamroth) { SchamrothView().dynamicTypeSize(...DynamicTypeSize.accessibility1) }
    }

    // MARK: - Clubbing

    @ViewBuilder
    private var clubbing: some View {
        TimeRangePicker(range: $range)
            .motion(Motion.standard, value: range)
        if let latest = sameFinger.last {
            header(latest)
            VStack(alignment: .leading, spacing: Spacing.tight) {
                Picker("Sign", selection: $kind) {
                    ForEach(SignKind.allCases, id: \.self) { Text($0.plainName).tag($0) }
                }
                .pickerStyle(.segmented)
                SignTrendCard(kind: kind, sessions: inRange)
                    .id("\(kind)-\(range)-\(hand)")
                    .transition(.opacity)
            }
            .motion(Motion.standard, value: kind)
            .motion(Motion.standard, value: range)
            latestCard(latest)
        } else {
            ExampleTrendCard(message: "Your trend appears here after 2 assessments of your \(hand.label.lowercased()) index finger.")
            Button("Start an assessment", action: startAssessment)
                .buttonStyle(.primaryAction)
        }
        AboutCard(title: "About clubbing", text: sign.about)
        ValidationCard(sign: sign)
        SourcesCard()
        if !inRange.isEmpty {
            assessments
        }
    }

    /// The latest result in large type, Walking Steadiness style.
    private func header(_ latest: ScanSession) -> some View {
        let state = latest.report.overall
        return VStack(alignment: .leading, spacing: 4) {
            Text("LATEST RESULT")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            Label(state.label, systemImage: state.symbol)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(state.color)
                .labelStyle(.titleOnly)
            Text("\(ReportCardView.dayText(latest.date)) · \(latest.handLabel) index")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }

    private func latestCard(_ latest: ScanSession) -> some View {
        let report = latest.report
        let angle = report.assessment.values[.lovibond]
        let checks = CheckSummary(readings: latest.signs).badge
        return NavigationLink(value: AppRoute.assessment(latest.id)) {
            SummaryCard(symbol: "doc.text.magnifyingglass", title: "Latest assessment", tint: Theme.accent,
                        date: ReportCardView.dayText(latest.date),
                        // No ± here until the December repeat scans back a day-to-day range;
                        // the assessment's own page still explains it.
                        value: report.noDip ? "≥180°" : angle.map { SignKind.lovibond.formatted($0) },
                        unit: "nail angle", state: report.overall, note: checks)
        }
        .buttonStyle(.pressableCard)
    }

    private var assessments: some View {
        VStack(alignment: .leading, spacing: Spacing.tight) {
            SectionLabel("Assessments in \(range.phrase)")
            ForEach(inRange.reversed().prefix(10)) { session in
                NavigationLink(value: AppRoute.assessment(session.id)) {
                    SessionRow(session: session)
                }
                .buttonStyle(.pressableCard)
            }
            if inRange.count > 10 {
                NavigationLink(value: AppRoute.allAssessments) {
                    LinkRow(symbol: "list.bullet", title: "All assessments")
                        .glassCard(cornerRadius: 20)
                }
                .buttonStyle(.pressableCard)
            }
        }
    }

    // MARK: - Signs not measured yet

    /// "About pallor", but names keep their capitals: Terry's, Schamroth.
    private var aboutTitle: String {
        switch sign {
        case .tipBands: return "About Terry's and half-and-half nails"
        case .schamroth: return "About the Schamroth window"
        default: return "About \(sign.title.lowercased())"
        }
    }

    @ViewBuilder
    private var notMeasured: some View {
        VStack(alignment: .leading, spacing: Spacing.tight) {
            Image(systemName: sign.symbol)
                .font(.system(size: 40))
                .foregroundStyle(Theme.category(sign.group))
                .accessibilityHidden(true)
            Text(sign.statusText.uppercased())
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            Text(sign.statusDetail)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        AboutCard(title: aboutTitle, text: sign.about)
        if sign == .tipBands {
            Button { showNailCheck = true } label: {
                Label("Try the nail appearance test", systemImage: sign.symbol)
            }
            .buttonStyle(.primaryAction)
        } else if sign == .schamroth {
            Button { showSchamroth = true } label: {
                Label("Try the Schamroth window test", systemImage: sign.symbol)
            }
            .buttonStyle(.primaryAction)
        }
    }
}
