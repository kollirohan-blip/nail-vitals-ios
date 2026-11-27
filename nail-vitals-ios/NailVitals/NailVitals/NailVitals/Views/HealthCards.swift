//
//  HealthCards.swift
//  NailVitals
//
//  The building blocks of Summary, Browse and the sign pages, following
//  the patterns of Apple's Health app: a card with a colored label and a
//  date, one big number with a small unit and a mini chart; a highlight
//  that leads with a sentence; category tiles; a 1M / 6M / 1Y picker; an
//  "About" card; and a hero card for sharing. Our own symbols and colors,
//  no copied artwork.
//

import SwiftUI

/// The top line of a card: a colored symbol and name, then the date and a
/// chevron when it opens something.
struct CardLabel: View {
    let symbol: String
    let title: String
    let tint: Color
    var date: String? = nil
    var opens = true

    var body: some View {
        // One line when it fits; at very large text the date goes under
        // the name rather than squeezing it.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                name.fixedSize()
                Spacer(minLength: 8)
                if let date { dateText(date).fixedSize() }
                chevron
            }
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    name
                    if let date { dateText(date) }
                }
                Spacer(minLength: 8)
                chevron
            }
        }
    }

    private var name: some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .labelStyle(.titleAndIcon)
    }

    private func dateText(_ date: String) -> some View {
        Text(date)
            .font(.subheadline)
            .foregroundStyle(Theme.secondaryText)
    }

    @ViewBuilder
    private var chevron: some View {
        if opens {
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
        }
    }
}

/// One sign or measure at a glance: label, a big value with its unit, an
/// optional state line, and an optional mini chart on the right.
struct SummaryCard<Trailing: View>: View {
    let symbol: String
    let title: String
    let tint: Color
    var date: String? = nil
    var value: String? = nil
    var unit: String? = nil
    var state: SignState? = nil
    var note: String? = nil
    var opens = true
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardLabel(symbol: symbol, title: title, tint: tint, date: date, opens: opens)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if let value {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(value)
                                .font(.system(.title, design: .rounded).weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Theme.text)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            if let unit {
                                Text(unit)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                    }
                    if let state {
                        Label(state.label, systemImage: state.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(state.color)
                    }
                    if let note {
                        Text(note)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                trailing()
            }
        }
        .padding(Spacing.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .glassCard(cornerRadius: 20)
    }
}

extension SummaryCard where Trailing == EmptyView {
    init(symbol: String, title: String, tint: Color, date: String? = nil, value: String? = nil, unit: String? = nil,
         state: SignState? = nil, note: String? = nil, opens: Bool = true) {
        self.init(symbol: symbol, title: title, tint: tint, date: date, value: value, unit: unit,
                  state: state, note: note, opens: opens) { EmptyView() }
    }
}

/// A few recent values as dots, the latest larger, under an optional
/// dashed limit line. Decoration for a card; the numbers are elsewhere.
struct MiniDots: View {
    let values: [Double]
    var limit: Double? = nil
    var tint: Color = Theme.accent

    var body: some View {
        GeometryReader { geo in
            let all = values + (limit.map { [$0] } ?? [])
            let lo = (all.min() ?? 0) - 1, hi = (all.max() ?? 1) + 1
            let w = geo.size.width, h = geo.size.height
            let y: (Double) -> CGFloat = { v in h - CGFloat((v - lo) / max(hi - lo, 0.001)) * h }
            ZStack {
                if let limit {
                    Path { p in p.move(to: CGPoint(x: 0, y: y(limit))); p.addLine(to: CGPoint(x: w, y: y(limit))) }
                        .stroke(Theme.secondaryText.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    let last = i == values.count - 1
                    Circle()
                        .fill(tint.opacity(last ? 1 : 0.55))
                        .frame(width: last ? 9 : 6, height: last ? 9 : 6)
                        .position(x: values.count == 1 ? w / 2 : w * CGFloat(i) / CGFloat(values.count - 1), y: y(v))
                }
            }
        }
        .frame(width: 76, height: 36)
        .accessibilityHidden(true)
    }
}

/// A highlight: a sentence first, then "latest" in color against "your
/// average" in gray, then anything below (a small chart, a button).
struct HighlightCard<Below: View>: View {
    let symbol: String
    let title: String
    let tint: Color
    let sentence: String
    var latest: (label: String, value: String)? = nil
    var average: (label: String, value: String)? = nil
    @ViewBuilder var below: () -> Below

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardLabel(symbol: symbol, title: title, tint: tint, opens: false)
            Text(sentence)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if latest != nil || average != nil {
                Divider()
                // Side by side when they fit; stacked at very large text.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Spacing.component) {
                        if let latest { figure(latest, color: tint).fixedSize() }
                        if let average { figure(average, color: Theme.secondaryText).fixedSize() }
                        Spacer(minLength: 0)
                    }
                    VStack(alignment: .leading, spacing: Spacing.tight) {
                        if let latest { figure(latest, color: tint) }
                        if let average { figure(average, color: Theme.secondaryText) }
                    }
                }
            }
            below()
        }
        .padding(Spacing.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
        .accessibilityElement(children: .combine)
    }

    private func figure(_ item: (label: String, value: String), color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(item.label).font(.subheadline.weight(.semibold)).foregroundStyle(color)
            }
            Text(item.value)
                .font(.system(.title2, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }
}

extension HighlightCard where Below == EmptyView {
    init(symbol: String, title: String, tint: Color, sentence: String,
         latest: (label: String, value: String)? = nil, average: (label: String, value: String)? = nil) {
        self.init(symbol: symbol, title: title, tint: tint, sentence: sentence, latest: latest, average: average) { EmptyView() }
    }
}

/// A tile in Browse's grid: symbol at the top, name and status below.
struct CategoryTile: View {
    let symbol: String
    let title: String
    let tint: Color
    var status: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(height: 30, alignment: .leading)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let status {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(Spacing.normal)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .contentShape(.rect)
        .glassCard(cornerRadius: 20)
        .accessibilityElement(children: .combine)
    }
}

/// The 1M / 6M / 1Y picker.
struct TimeRangePicker: View {
    @Binding var range: TrendRange

    var body: some View {
        Picker("Time range", selection: $range) {
            ForEach(TrendRange.allCases) { Text($0.label).tag($0).accessibilityLabel($0.phrase) }
        }
        .pickerStyle(.segmented)
    }
}

/// "About ..." with an explanation.
struct AboutCard: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }
}

/// A large explanatory card with a symbol, a title, a few points and the
/// action, like the Health app's sharing card.
struct FeatureHeroCard<Actions: View>: View {
    nonisolated struct Point: Identifiable {
        let symbol: String
        let title: String
        let text: String
        var id: String { title }
    }

    let symbol: String
    let title: String
    let points: [Point]
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(spacing: Spacing.component) {
            Image(systemName: symbol)
                .font(.system(size: 52))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: Spacing.normal) {
                ForEach(points) { point in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: point.symbol)
                            .font(.title3)
                            .foregroundStyle(Theme.accent)
                            .frame(width: 30)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(point.title).font(.headline)
                            Text(point.text)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            VStack(spacing: 10) { actions() }
        }
        .padding(Spacing.component)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 24)
    }
}

/// A row in a list of links: symbol, title, chevron.
struct LinkRow: View {
    let symbol: String
    let title: String
    var tint: Color = Theme.accent

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(tint)
                .frame(width: 26)
                .accessibilityHidden(true)
            Text(title)
                .font(.body)
                .foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.normal)
        .frame(minHeight: 50)
        .contentShape(.rect)
    }
}

/// A faded, clearly labelled example of what a trend looks like, for
/// before there is one. No numbers: it's a picture of the idea, not data.
struct ExampleTrendCard: View {
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.normal) {
            HStack {
                Text("Example")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.07), in: Capsule())
                Spacer()
            }
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                // A gently varying line under a dashed limit, in gray.
                let ys: [CGFloat] = [0.70, 0.62, 0.66, 0.58, 0.63, 0.60]
                ZStack {
                    Rectangle()
                        .fill(Theme.aligned.opacity(0.08))
                        .frame(height: h * 0.55)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h * 0.3))
                        p.addLine(to: CGPoint(x: w, y: h * 0.3))
                    }
                    .stroke(Color.primary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    Path { p in
                        for (i, y) in ys.enumerated() {
                            let pt = CGPoint(x: w * CGFloat(i) / CGFloat(ys.count - 1), y: h * y)
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(Color.primary.opacity(0.3), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    ForEach(ys.indices, id: \.self) { i in
                        Circle()
                            .fill(Color.primary.opacity(0.3))
                            .frame(width: 8, height: 8)
                            .position(x: w * CGFloat(i) / CGFloat(ys.count - 1), y: h * ys[i])
                    }
                }
            }
            .frame(height: 110)
            .accessibilityHidden(true)
            Text(message.trimmingCharacters(in: .whitespaces))
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.normal)
        .glassCard(cornerRadius: 20)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Example trend. \(message)")
    }
}
