import Charts
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct InsightsView: View {
    @State private var model: InsightsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var now = Date.now

    public init(model: InsightsViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        NavigationStack {
            Group {
                if model.isEmpty {
                    ContentUnavailableView {
                        Label("No mornings yet", systemImage: "sunrise")
                    } description: {
                        Text("After your first wake-up you'll see your streak, and how quickly you get up.")
                    }
                } else {
                    content(model.summary(now: now))
                }
            }
            .foregroundStyle(Palette.text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                if summary.missions.count > 1 { missionsCard(summary) }
                if summary.emergencies > 0 {
                    Text("Emergency stops in the last two weeks: \(summary.emergencies). They don't count as wake-ups.")
                        .font(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Spacing.xs)
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.xs)
        }
    }

    // MARK: - Streak

    private func streakCard(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(summary.streak == 1 ? "1 day in a row" : "\(summary.streak) days in a row").font(Typography.hero)
                Text(text(for: summary.insight))
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                ForEach(summary.week) { day in
                    VStack(spacing: 6) {
                        Image(systemName: day.wokeUp ? "sun.max.fill" : "circle.dotted")
                            .font(.title3)
                            .foregroundStyle(day.wokeUp ? Palette.accent : Palette.textSecondary.opacity(0.6))
                            .frame(height: 26)
                        Text(day.symbol)
                            .font(.caption.weight(day.isToday ? .semibold : .regular))
                            .foregroundStyle(day.isToday ? Palette.text : Palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide)))
                    .accessibilityValue(day.wokeUp ? "Woke up" : "No wake-up")
                }
            }
        }
        .padding(Spacing.l - Spacing.xxs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SkyScene(sunrise: 0.35, dash: 0, horizon: 1.5))
        .clipShape(.rect(cornerRadius: Radius.card))
    }

    private func text(for insight: Insight) -> LocalizedStringKey {
        switch insight {
        case .faster(let seconds): "You got up \(Self.format(seconds)) faster than the week before."
        case .slower(let seconds): "Mornings took \(Self.format(seconds)) longer than the week before. A little more sleep may help."
        case .firstRing(let count, let total): "Up on the first ring \(count) of \(total) times this week."
        case .steady(let minutes, let time):
            "Steady: always within \(minutes) minutes of \(time.formatted(date: .omitted, time: .shortened))."
        case .gettingStarted: "A few more mornings and you'll see a pattern here."
        }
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
        tile("To get up", summary.averageSecondsToGetUp.map(Self.format) ?? "–")
        tile("First ring", summary.firstRing.map { Self.percent($0.count, $0.of) } ?? "–")
        if let checks = summary.checksPassed {
            tile("Stayed up", Self.percent(checks.count, checks.of))
        } else {
            tile("Best streak", summary.bestStreak.formatted())
        }
    }

    private func tile(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(value).font(Typography.figure).monospacedDigit().minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(Palette.textSecondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        .cardBackground(cornerRadius: Radius.control)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Chart

    private func chartCard(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Picker("Chart", selection: $model.metric) {
                ForEach(InsightsViewModel.Metric.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Group {
                switch model.metric {
                case .timeToGetUp: timeToGetUp(summary.chart)
                case .wakeUpTime: wakeUpTime(summary.chart)
                }
            }
            .frame(height: 190)
            Text(model.metric == .timeToGetUp
                ? "Minutes from the first ring until your mission was done, last 14 days."
                : "When you were up, last 14 days.")
                .font(.footnote)
                .foregroundStyle(Palette.textSecondary)
        }
        .padding(Spacing.l - Spacing.xxs)
        .cardBackground()
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.metric)
    }

    @ViewBuilder
    private func timeToGetUp(_ points: [DayPoint]) -> some View {
        if points.contains(where: { $0.minutesToGetUp != nil }) {
            Chart(points) { point in
                if let minutes = point.minutesToGetUp {
                    BarMark(x: .value("Day", point.day, unit: .day), y: .value("Minutes", minutes), width: .ratio(0.55))
                        .foregroundStyle(Palette.accent)
                        .clipShape(.capsule)
                }
            }
            .chartXScale(domain: domain)
            .chartXAxis { dayAxis }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Palette.raised)
                    AxisValueLabel {
                        if let minutes = value.as(Double.self) { Text("\(minutes.formatted()) min") }
                    }
                    .foregroundStyle(Palette.textSecondary)
                }
            }
        } else {
            Text("From your next wake-up on, you'll see here how long it takes you to get up.")
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func wakeUpTime(_ points: [DayPoint]) -> some View {
        Chart(points) { point in
            LineMark(x: .value("Day", point.day, unit: .day), y: .value("Time", point.timeOfDay))
                .foregroundStyle(Palette.accent.opacity(0.35))
                .interpolationMethod(.monotone)
            PointMark(x: .value("Day", point.day, unit: .day), y: .value("Time", point.timeOfDay))
                .foregroundStyle(Palette.accent)
                .symbolSize(70)
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: .automatic(includesZero: false, reversed: true))
        .chartXAxis { dayAxis }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) {
                AxisGridLine().foregroundStyle(Palette.raised)
                AxisValueLabel(format: .dateTime.hour().minute()).foregroundStyle(Palette.textSecondary)
            }
        }
    }

    private var dayAxis: some AxisContent {
        AxisMarks(values: .stride(by: .day, count: 2)) {
            AxisValueLabel(format: .dateTime.day(), centered: true).foregroundStyle(Palette.textSecondary)
        }
    }

    /// Always the full two weeks, so one early bar doesn't fill the whole chart.
    private var domain: ClosedRange<Date> {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: 1 - InsightsSummary.days, to: today) ?? today
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        return start...max(end, start)
    }

    // MARK: - Missions

    private func missionsCard(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("Missions").font(Typography.title)
            ForEach(summary.missions) { stat in
                HStack(spacing: Spacing.s) {
                    Image(systemName: stat.mission.systemImage)
                        .foregroundStyle(Palette.accent)
                        .frame(width: 28)
                    Text(stat.mission.title)
                    Spacer()
                    Text("\(stat.count) × \(Self.format(stat.averageSeconds))")
                        .monospacedDigit()
                        .foregroundStyle(Palette.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Spacing.l - Spacing.xxs)
        .cardBackground()
    }

    // MARK: - Formatting

    private static func format(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded()).formatted(
            .units(allowed: [.minutes, .seconds], width: .narrow, maximumUnitCount: 2)
        )
    }

    private static func percent(_ count: Int, _ total: Int) -> String {
        (Double(count) / Double(max(total, 1))).formatted(.percent.precision(.fractionLength(0)))
    }
}
