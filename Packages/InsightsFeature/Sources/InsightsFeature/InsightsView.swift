import Charts
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct InsightsView: View {
    @State private var model: InsightsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date.now

    public init(model: InsightsViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        NavigationStack {
            Group {
                if model.isEmpty {
                    ContentUnavailableView {
                        Label("No wake-ups yet", systemImage: "chart.bar.xaxis")
                    } description: {
                        Text("Solve your first wake-up challenge and your streak and stats will show up here.")
                    }
                } else {
                    content(model.summary(now: now))
                }
            }
            .background(Palette.canvas)
            .navigationTitle("Insights")
        }
        .onAppear { now = .now }
        .onChange(of: scenePhase) { now = .now }
    }

    private func content(_ summary: InsightsSummary) -> some View {
        ScrollView {
            VStack(spacing: Spacing.m) {
                streakCard(summary)
                tiles(summary)
                chartCard(summary)
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.xs)
        }
    }

    // MARK: - Streak

    private func streakCard(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Current streak")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
                Text(summary.streak == 1 ? "1 day" : "\(summary.streak) days").font(Typography.hero)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                ForEach(summary.week) { day in
                    VStack(spacing: 6) {
                        Image(systemName: day.wokeUp ? "sun.max.fill" : "circle.dotted")
                            .font(.title3)
                            .foregroundStyle(day.wokeUp ? Palette.accent : .white.opacity(0.4))
                            .frame(height: 26)
                        Text(day.symbol)
                            .font(.caption.weight(day.isToday ? .bold : .regular))
                            .foregroundStyle(.white.opacity(day.isToday ? 1 : 0.75))
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide)))
                    .accessibilityValue(day.wokeUp ? "Woke up" : "No wake-up")
                }
            }
        }
        .padding(Spacing.l - Spacing.xxs)
        .foregroundStyle(.white)
        .background(SkyScene(sunrise: 0.1, dash: 0, horizon: 1.4))
        .clipShape(.rect(cornerRadius: Radius.card))
        .environment(\.colorScheme, .dark)
    }

    // MARK: - Tiles

    private func tiles(_ summary: InsightsSummary) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.s) { tileContent(summary) }
            VStack(spacing: Spacing.s) { tileContent(summary) }
        }
    }

    @ViewBuilder
    private func tileContent(_ summary: InsightsSummary) -> some View {
        tile("Best streak", Text(summary.bestStreak, format: .number))
        tile("Average solve", Text(Duration.seconds(summary.averageSolveSeconds).formatted(
            .units(allowed: [.minutes, .seconds], width: .narrow, maximumUnitCount: 2)
        )))
        tile("Wake-ups", Text(summary.total, format: .number))
    }

    private func tile(_ title: LocalizedStringKey, _ value: Text) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            value.font(Typography.figure)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        .cardBackground(cornerRadius: Radius.control)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Chart

    private func chartCard(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Time to wake up").font(Typography.title)
            Text("Seconds it took to solve the challenge, last 14 days. Lower is better.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Chart(summary.chart) { point in
                BarMark(
                    x: .value("Day", point.day, unit: .day),
                    y: .value("Seconds", point.seconds)
                )
                .foregroundStyle(Palette.accent.gradient)
                .clipShape(.capsule)
            }
            .chartXScale(domain: chartDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 2)) {
                    AxisValueLabel(format: .dateTime.day(), centered: true)
                }
            }
            .chartYAxisLabel("seconds")
            .frame(height: 190)
        }
        .padding(Spacing.l - Spacing.xxs)
        .cardBackground()
    }

    /// Always the full two weeks, so one early bar doesn't fill the whole chart.
    private var chartDomain: ClosedRange<Date> {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: 1 - InsightsSummary.chartDays, to: today) ?? today
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        return start...max(end, start)
    }
}
