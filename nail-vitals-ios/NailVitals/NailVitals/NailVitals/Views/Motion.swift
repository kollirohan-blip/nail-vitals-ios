//
//  Motion.swift
//  NailVitals
//
//  One small set of timings for everything that moves on the app's own
//  screens, so motion feels like one hand made it: quick for a press,
//  standard for content changing place, and one slower, settling move for
//  the moment a screen is about (the dial sweeping to a result). All of
//  it stops with Reduce Motion on: things simply appear.
//
//  The camera screens keep their own timings; they follow live frames.
//

import SwiftUI

enum Motion {
    /// A press, a toggle, a chevron turning: over in about a fifth of a
    /// second, no bounce.
    static let quick = Animation.snappy(duration: 0.22)
    /// Content appearing, leaving or changing place.
    static let standard = Animation.smooth(duration: 0.36)
    /// The one moment a screen is about. Settles with a slight ease, so a
    /// measurement never looks like it's wobbling.
    static let hero = Animation.spring(duration: 0.85, bounce: 0.1)
    /// The gap between items that arrive one after another.
    static let stagger = 0.07
}

/// `withAnimation` for the app's own screens: with Reduce Motion on, the
/// change just happens. Use it wherever a tap moves, slides, zooms or
/// scrolls something.
func withMotion<Result>(_ animation: Animation? = Motion.standard, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : animation, body)
}

extension EnvironmentValues {
    /// False while the launch splash covers the app, so entrances wait to
    /// play until they can be seen.
    @Entry var splashFinished = true
}

extension View {
    /// Animates changes of `value`; with Reduce Motion on they just happen.
    func motion<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(MotionOnChange(animation: animation, value: value))
    }

    /// Fades and rises into place the first time it appears. `index`
    /// staggers a group, top to bottom.
    func arrives(_ index: Int = 0) -> some View {
        modifier(Arrives(index: index))
    }
}

private struct MotionOnChange<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

private struct Arrives: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.splashFinished) private var splashFinished

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear(perform: arrive)
            .onChange(of: splashFinished) { arrive() }
    }

    private func arrive() {
        guard !shown, splashFinished else { return }
        let animation = reduceMotion ? Animation.easeOut(duration: 0.15)
            : Motion.standard.delay(Double(index) * Motion.stagger)
        withAnimation(animation) { shown = true }
    }
}

/// A number that counts to its value in step with whatever animates
/// `value` (the dial beside it).
struct RollingNumber: View, Animatable {
    var value: Double
    let text: (Double) -> String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(text(value))
    }
}

/// A chevron that turns over when its section opens.
struct DisclosureChevron: View {
    let open: Bool

    var body: some View {
        Image(systemName: "chevron.down")
            .rotationEffect(.degrees(open ? 180 : 0))
            .motion(Motion.quick, value: open)
            .accessibilityHidden(true)
    }
}

extension AnyTransition {
    /// A section opening under its heading: fades in, dropping a few points.
    static var unfold: AnyTransition { .opacity.combined(with: .offset(y: -6)) }
}
