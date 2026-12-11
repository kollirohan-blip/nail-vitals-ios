//
//  ShareView.swift
//  NailVitals
//
//  Share with your doctor, laid out like the Health app's sharing card:
//  what's included, that you choose, and that nothing leaves the phone
//  until you do. Today it shares the latest assessment as a health-record
//  (FHIR) file; the doctor PDF arrives later, and until then there's no
//  button for it.
//

import SwiftUI

struct ShareView: View {
    @ObservedObject var history: ScanHistory

    @State private var exportFile: ShareFile?
    @State private var exportError: String?

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.component) {
                FeatureHeroCard(symbol: "stethoscope", title: "Share with your doctor", points: [
                    .init(symbol: "hand.raised", title: "You choose",
                          text: "Nothing is sent unless you share it, and you pick where it goes."),
                    .init(symbol: "list.bullet.clipboard", title: "What's included",
                          text: "The date, the finger, the three signs with your nail-angle readings, and the published limits with their source."),
                    .init(symbol: "lock", title: "Private",
                          text: saveCapturesForTesting
                              ? "It's made on this phone. Photos are never included. This research build saves them on this phone for the accuracy study."
                              : "It's made on this phone. Photos are never included; the app doesn't keep them."),
                ]) {
                    if let latest = history.latest {
                        Button { share(latest) } label: {
                            Label("Share latest assessment", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.primaryAction)
                        Text("Health-record file (FHIR), \(ReportCardView.dayText(latest.date))")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    } else {
                        Text("Sharing becomes available after your first assessment.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    if let exportError {
                        Text(exportError)
                            .font(.footnote)
                            .foregroundStyle(Theme.destructive)
                    }
                }
                Text("To share an older assessment, open it from Summary → All assessments.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                SafetyNote()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, Spacing.tight)
        }
        .background(AppBackground())
        .navigationTitle("Share")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $exportFile) { file in
            ActivityView(items: [file.url])
        }
    }

    private func share(_ session: ScanSession) {
        do {
            exportFile = ShareFile(url: try FHIRExport.file(for: session))
            exportError = nil
        } catch {
            exportError = "Couldn't create the file. Try again."
        }
    }
}
