//
//  AppRoutes.swift
//  NailVitals
//
//  Where Summary and Browse can go, and the cards several pages share:
//  what we've tested so far, and the sources behind the limits.
//

import SwiftUI

/// A page any tab can open.
enum AppRoute: Hashable {
    case sign(NailSign)
    case assessment(UUID)
    case allAssessments
    case share
    case howToScan
    case howItMeasures
}

/// The page for a route.
struct RouteDestination: View {
    let route: AppRoute
    @ObservedObject var history: ScanHistory
    /// Zooms the page open from the card it came from, when given.
    var zoomFrom: Namespace.ID? = nil

    var body: some View {
        switch route {
        case .sign(let sign):
            SignOverviewView(sign: sign, history: history)
                .modifier(ZoomIn(id: route, namespace: zoomFrom))
        case .assessment(let id):
            SessionDetailView(history: history, id: id)
                .modifier(ZoomIn(id: route, namespace: zoomFrom))
        case .allAssessments:
            AssessmentsListView(history: history)
        case .share:
            ShareView(history: history)
        case .howToScan:
            PoseGuideView(embedded: true)
                .toolbar(.hidden, for: .tabBar)
        case .howItMeasures:
            AboutMeasurementsContent()
                .navigationTitle("How it measures")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.hidden, for: .tabBar)
        }
    }
}

/// The zoom from a card into its page.
private struct ZoomIn: ViewModifier {
    let id: AppRoute
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}

/// Every assessment on this phone, newest first.
struct AssessmentsListView: View {
    @ObservedObject var history: ScanHistory
    var sign: NailSign? = nil

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Spacing.tight) {
                ForEach(history.sessions.reversed()) { session in
                    NavigationLink(value: AppRoute.assessment(session.id)) {
                        SessionRow(session: session)
                    }
                    .buttonStyle(.pressableCard)
                }
                Text(saveCapturesForTesting
                     ? "Research build: your numbers and scan photos are saved on this phone. The app never sends them anywhere."
                     : "Only the numbers are saved, on this phone. Photos aren't kept.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.top, Spacing.tight)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, Spacing.tight)
        }
        .background(AppBackground())
        .navigationTitle("All assessments")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// "What we've tested so far": our own test numbers for a sign, from the
/// bundled validation.json.
struct ValidationCard: View {
    let sign: NailSign

    var body: some View {
        if let validation = ValidationData.bundled[sign] {
            VStack(alignment: .leading, spacing: 10) {
                Text("What we've tested so far")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                ForEach(validation.lines, id: \.label) { line in
                    HStack(alignment: .firstTextBaseline) {
                        Text(line.label)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 12)
                        Text(line.value)
                            .font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let note = validation.note {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("From our own development tests, last updated \(validation.updated).")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Spacing.normal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 20)
        }
    }
}

/// The studies behind the limits and averages, each one tap away.
struct SourcesCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sources")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(Source.all, id: \.url) { source in
                if let url = URL(string: source.url) {
                    Link(destination: url) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(source.short)
                                    .font(.subheadline.weight(.semibold))
                                Image(systemName: "arrow.up.right")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(Theme.accent)
                            Text(source.finding)
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .accessibilityLabel("\(source.short): \(source.finding) Opens the study.")
                }
            }
            Text("The limits come from studies that measured fingers directly. Whether they hold exactly for a phone photo is what our own tests check.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }
}
