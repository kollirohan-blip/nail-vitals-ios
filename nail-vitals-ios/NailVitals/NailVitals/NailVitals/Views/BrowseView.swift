//
//  BrowseView.swift
//  NailVitals
//
//  The Browse tab, like the Health app's Browse: search, a grid of the
//  nail signs (each opens its page), how-to and science pages, and your
//  data. Replaces the old Learn tab and Home's "More tests".
//

import SwiftUI

struct BrowseView: View {
    @ObservedObject var history: ScanHistory
    var onStartModelScan: () -> Void = {}

    @State private var query = ""
    @State private var showSettings = false

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    private func matches(_ texts: String...) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty || texts.contains { $0.localizedCaseInsensitiveContains(q) }
    }

    private var signs: [NailSign] { NailSign.allCases.filter { matches($0.title, $0.summary) } }

    private struct Topic: Identifiable {
        let route: AppRoute
        let symbol: String
        let title: String
        let keywords: String
        var id: String { title }
    }

    private let learn: [Topic] = [
        Topic(route: .howToScan, symbol: "hand.point.up.left", title: "How to scan", keywords: "pose hold finger camera photo"),
        Topic(route: .howItMeasures, symbol: "angle", title: "How the app measures", keywords: "angle limit science sources lovibond hyponychial ratio"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.component) {
                    if !signs.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.tight) {
                            Text("Nail signs")
                                .font(.title2.weight(.bold))
                                .accessibilityAddTraits(.isHeader)
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(signs, id: \.self) { sign in
                                    NavigationLink(value: AppRoute.sign(sign)) {
                                        CategoryTile(symbol: sign.symbol, title: sign.title,
                                                     tint: Theme.category(sign.group), status: sign.statusText)
                                    }
                                    .buttonStyle(.pressableCard)
                                }
                            }
                        }
                    }
                    let topics = learn.filter { matches($0.title, $0.keywords) }
                    if !topics.isEmpty {
                        section("Learn") {
                            ForEach(Array(topics.enumerated()), id: \.element.id) { index, topic in
                                if index > 0 { Divider().padding(.leading, 54) }
                                NavigationLink(value: topic.route) {
                                    LinkRow(symbol: topic.symbol, title: topic.title)
                                }
                                .buttonStyle(.pressableCard)
                            }
                        }
                    }
                    if matches("Share with your doctor", "Settings", "data privacy delete") {
                        section("Your data") {
                            NavigationLink(value: AppRoute.share) {
                                LinkRow(symbol: "square.and.arrow.up", title: "Share with your doctor")
                            }
                            .buttonStyle(.pressableCard)
                            Divider().padding(.leading, 54)
                            Button { showSettings = true } label: {
                                LinkRow(symbol: "gearshape", title: "Settings")
                            }
                            .buttonStyle(.pressableCard)
                        }
                    }
                    if signs.isEmpty && !matches("Share with your doctor", "Settings")
                        && learn.allSatisfy({ !matches($0.title, $0.keywords) }) {
                        Text("No results for \u{201C}\(query)\u{201D}.")
                            .font(.body)
                            .foregroundStyle(Theme.secondaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.top, Spacing.section)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, Spacing.component)
            }
            .background(AppBackground())
            .navigationTitle("Browse")
            .searchable(text: $query, prompt: "Search")
            .navigationDestination(for: AppRoute.self) { RouteDestination(route: $0, history: history) }
            .sheet(isPresented: $showSettings) {
                SettingsView(history: history, onStartModelScan: onStartModelScan)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.tight) {
            Text(title)
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content() }
                .glassCard(cornerRadius: 20)
        }
    }
}
