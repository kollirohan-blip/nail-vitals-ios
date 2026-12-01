//
//  Styles.swift
//  NailVitals
//
//  Shared styling: a solid capsule for the main action, a quiet text
//  button for secondary ones, and cards. Flat in both looks: white cards
//  with a hairline edge in Classic, dark gray cards on black in Dark.
//

import SwiftUI

/// Main action: solid capsule; dims when disabled.
struct GlowButtonStyle: ButtonStyle {
    var color: Color = Theme.aligned

    func makeBody(configuration: Configuration) -> some View {
        GlowButtonBody(configuration: configuration, color: color)
    }

    private struct GlowButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let color: Color
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            configuration.label
                .font(.body.weight(.semibold))
                // Bright fills in Dark take black text; deep fills in Classic, white.
                .foregroundColor(scheme == .dark ? .black : .white)
                .padding(.horizontal, 28)
                .padding(.vertical, 13)
                .background(Capsule().fill(color))
                .shadow(color: .black.opacity(scheme == .light && isEnabled ? 0.12 : 0),
                        radius: configuration.isPressed ? 4 : 8, y: 3)
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .opacity(isEnabled ? 1 : 0.4)
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
        }
    }
}

/// A tappable card, row or tile: it dips and dims the moment it's pressed,
/// so the tap is confirmed at once and nobody taps twice to be sure.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableBody(configuration: configuration)
    }

    private struct PressableBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .opacity(configuration.isPressed ? 0.72 : 1)
                .animation(Motion.quick, value: configuration.isPressed)
        }
    }
}

extension ButtonStyle where Self == PressableCardStyle {
    static var pressableCard: PressableCardStyle { PressableCardStyle() }
}

/// The one main action on a screen: a full-width accent button.
struct PrimaryActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, Spacing.normal)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryActionStyle {
    static var primaryAction: PrimaryActionStyle { PrimaryActionStyle() }
}

/// A headline measurement: large rounded tabular numerals. The numbers
/// are the product, so they are the most designed thing on screen.
private struct HeroNumber: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 52

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

extension View {
    func heroNumber() -> some View { modifier(HeroNumber()) }
}

/// A small label above a group of content.
struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Secondary action: plain text that dims while pressed.
struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundColor(.primary.opacity(configuration.isPressed ? 0.5 : 0.85))
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
    }
}

/// The home side's backdrop: plain light gray in Classic, black in Dark.
struct AppBackground: View {
    var body: some View {
        Theme.background.ignoresSafeArea()
    }
}

/// The safety line every result shows.
struct SafetyNote: View {
    var body: some View {
        Text("A screening aid, not a diagnosis. This tool flags a pattern that may be worth discussing with a doctor. It does not diagnose any condition.")
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.primary.opacity(0.6))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}

/// A glass card for screens with nothing to show yet.
struct EmptyStateCard: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(Color.primary.opacity(0.6))
                .accessibilityHidden(true)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.text)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.primary.opacity(0.65))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .glassCard()
    }
}

extension View {
    /// A card: white in Classic, dark gray in Dark.
    func glassCard(cornerRadius: CGFloat = 24) -> some View {
        modifier(CardBackground(cornerRadius: cornerRadius, kind: .glass))
    }

    /// A card on the camera side's screens; same surface as glassCard.
    func glassPanel(cornerRadius: CGFloat = 20) -> some View {
        modifier(CardBackground(cornerRadius: cornerRadius, kind: .panel))
    }

    /// A small tile inside a screen (sign chips): faint fill in Dark, white
    /// with a hairline edge in Classic.
    func tileBackground(cornerRadius: CGFloat = 14) -> some View {
        modifier(CardBackground(cornerRadius: cornerRadius, kind: .tile))
    }
}

extension View {
    /// A round control's surface: a white disc with a soft shadow in
    /// Classic, a dark gray disc in Dark.
    func roundSurface() -> some View {
        modifier(RoundSurface())
    }
}

private struct RoundSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if scheme == .light {
            content.background {
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().stroke(Color.black.opacity(0.06), lineWidth: 1))
                    .shadow(color: .black.opacity(0.08), radius: 14, y: 5)
            }
        } else {
            content.background {
                Circle()
                    .fill(Theme.card)
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
        }
    }
}

private struct CardBackground: ViewModifier {
    enum Kind { case glass, panel, tile }

    let cornerRadius: CGFloat
    let kind: Kind
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if scheme == .light {
            content
                .background(Color.white, in: shape)
                .overlay(shape.stroke(Color.black.opacity(0.07), lineWidth: 1))
                .shadow(color: .black.opacity(kind == .tile ? 0 : 0.05), radius: 12, y: 4)
        } else {
            switch kind {
            case .glass, .panel:
                content
                    .background(Theme.card, in: shape)
                    .overlay(shape.stroke(Color.white.opacity(0.08), lineWidth: 1))
            case .tile:
                content.background(Color.white.opacity(0.06), in: shape)
            }
        }
    }
}
