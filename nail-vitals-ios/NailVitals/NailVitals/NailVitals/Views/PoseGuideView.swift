//
//  PoseGuideView.swift
//  NailVitals
//
//  "How to hold your finger": shown once after the first launch and from
//  the "?" button on the camera screen. The reference study (Husarik 2002)
//  fixed the finger's position to avoid rotation; a home user has only
//  these instructions, so they are part of the measurement. Also the
//  Learn tab's "How to scan" page (`embedded`).
//

import SwiftUI

struct PoseGuideView: View {
    /// Pushed inside the Learn tab: no "Got it" button, the home backdrop.
    var embedded = false

    @Environment(\.dismiss) private var dismiss

    private let steps = [
        ("hand.point.up.left.fill", "Use your right index finger. The left is fine too; pick it on Summary or in the camera's ••• menu."),
        ("rectangle.portrait", "Point it straight up in front of a plain, light wall, in good light. No plain wall? Hold a sheet of white paper behind your finger. Wood or beige backgrounds close to your skin color make the app ask for a retake."),
        ("circle.circle", "Rings can stay on. If the app can't find your finger, try taking off rings on that finger."),
        ("flashlight.on.fill", "In dim light or with harsh shadows, turn on the light from the camera's ••• menu."),
        ("rotate.3d", "Turn your hand so the camera sees the side of your finger. The nail should look like a thin edge, not a flat surface."),
        ("hand.raised", "Keep the finger straight and steady. Resting your elbow on a table helps."),
        ("checkmark.circle", "A glowing glove wraps your finger as it gets close. When it turns green, hold still: the photo takes itself. The app takes 3 readings for a steadier result."),
        ("speaker.wave.2", "Voice guidance sounds most natural with a Premium voice: Settings → Accessibility → Spoken Content → Voices → English. It's a free download. Turn the voice off in the camera's ••• menu."),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Text("How to hold your finger")
                    .font(.title.weight(.bold))
                    .foregroundColor(Theme.text)
                    .padding(.top, 28)

                HStack(spacing: 14) {
                    example(good: true, caption: "Side view: nail seen edge-on") {
                        FingerProfileShape()
                            .stroke(Theme.aligned, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                            .shadow(color: Theme.aligned.opacity(0.6), radius: 8)
                    }
                    example(good: false, caption: "Nail facing the camera") {
                        FingerFrontShape()
                            .stroke(Theme.attention, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                            .shadow(color: Theme.attention.opacity(0.5), radius: 8)
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: step.0)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.primary.opacity(0.7))
                                .frame(width: 26)
                                .accessibilityHidden(true)
                            Text(step.1)
                                .font(.subheadline)
                                .foregroundColor(.primary.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(18)
                .glassPanel(cornerRadius: 20)

                if !embedded {
                    Button("Got it") { dismiss() }
                        .buttonStyle(GlowButtonStyle(color: .primary))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(AppBackground())
    }

    private func example(good: Bool, caption: String, @ViewBuilder drawing: () -> some View) -> some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topTrailing) {
                drawing()
                    .frame(width: 90, height: 110)
                    .padding(12)
                Image(systemName: good ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 22))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, good ? Theme.aligned : Theme.attention)
            }
            Text(caption)
                .font(.footnote.weight(.medium))
                .foregroundColor(.primary.opacity(0.8))
                .multilineTextAlignment(.center)
                .frame(height: 34, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .tileBackground(cornerRadius: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(good ? "Do this" : "Not this"): \(caption)")
    }
}

/// A finger pointing up with the nail facing the viewer: the flat nail
/// plate shows, which hides the profile the app measures.
struct FingerFrontShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height) }
        var path = Path()
        path.move(to: p(0.22, 1.0))
        path.addLine(to: p(0.22, 0.3))
        path.addCurve(to: p(0.78, 0.3), control1: p(0.22, -0.05), control2: p(0.78, -0.05))
        path.addLine(to: p(0.78, 1.0))
        // The nail plate
        path.addRoundedRect(in: CGRect(x: rect.minX + 0.33 * rect.width, y: rect.minY + 0.1 * rect.height,
                                       width: 0.34 * rect.width, height: 0.32 * rect.height),
                            cornerSize: CGSize(width: 0.14 * rect.width, height: 0.12 * rect.height))
        return path
    }
}

#Preview {
    PoseGuideView()
}
