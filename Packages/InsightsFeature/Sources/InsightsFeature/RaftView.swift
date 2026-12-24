import Charts
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Every morning the user got up is an otter that joined. Below, what the mornings were like.
public struct RaftView: View {
    @State private var model: RaftViewModel
    private let onClose: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var now = Date.now

    public init(model: RaftViewModel, onClose: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    public var body: some View {
        let summary = model.summary(now: now)
        ScrollView {
            VStack(spacing: 0) {
                RaftScene(size: summary.raft)
                    .frame(height: dynamicTypeSize.isAccessibilitySize ? 220 : 380)
                    .padding(.top, 72)
                    .padding(.bottom, Spacing.xl)
                details(summary)
                    .padding(Spacing.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        UnevenRoundedRectangle(topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet)
                            .fill(Palette.canvas)
                            .padding(.bottom, -1000)
                    }
            }
        }
        .foregroundStyle(Palette.text)
        .background { SeaBackground() }
        .overlay(alignment: .top) {
            HStack {
                Text("Your raft").font(Typography.hero).foregroundStyle(Palette.onSea).accessibilityAddTraits(.isHeader)
                Spacer()
                IconButton("Close", systemImage: "xmark", role: .plain, action: onClose)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.xs)
            .background { SeaBackground() }
        }
        .onAppear { now = .now }
        .onChange(of: scenePhase) { now = .now }
    }

    private func details(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(summary.raft == 1 ? "Only Pebble, for now" : "\(summary.raft) otters holding on")
                    .font(Typography.hero)
                    .kerning(-0.8)
                    .minimumScaleFactor(0.7)
                Text("Get up and one more joins. Miss a morning and nobody lets go.").font(Typography.body)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            if summary.raft > 1 {
                figures(summary)
                Text(summary.missing == 1 ? "One more, and the raft reaches the bay." : "\(summary.missing) more, and the raft reaches the bay.")
                    .font(Typography.callout)
                    .foregroundStyle(Palette.textSecondary)
                chart(summary)
                if summary.missions.count > 1 { missions(summary) }
                if summary.emergencies > 0 {
                    Text("Emergency stops in the last two weeks: \(summary.emergencies). Nobody joined, and nobody left.")
                        .font(Typography.detail)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
    }

    // MARK: - Figures

    private func figures(_ summary: InsightsSummary) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.s)) : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.s))
        return layout {
            figure(summary.averageSecondsToGetUp.map(Self.format) ?? "–", "to get up")
            figure(summary.firstRing.map { String(app: "\($0.count) of \($0.of)") } ?? "–", "first ring")
            figure(summary.checksPassed.map { String(app: "\($0.count) of \($0.of)") } ?? "–", "stayed up")
        }
    }

    private func figure(_ value: String, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Rectangle().fill(Palette.rule).frame(height: 1.5).padding(.bottom, Spacing.xs)
            Text(value).font(Typography.title).minimumScaleFactor(0.6)
            Text(title).font(Typography.detail).foregroundStyle(Palette.textSecondary).minimumScaleFactor(0.75)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Chart

    private func chart(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(text(for: summary.insight)).font(Typography.headline).fixedSize(horizontal: false, vertical: true)
            ChoiceBar(selection: $model.metric, values: RaftViewModel.Metric.allCases) { Text($0.title) }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Group {
                switch model.metric {
                case .timeToGetUp: timeToGetUp(summary.chart)
                case .wakeUpTime: wakeUpTime(summary.chart)
                }
            }
            .frame(height: 190)
            Text(model.metric == .timeToGetUp
                ? "Minutes from the first ring until Pebble was back, last 14 days."
                : "When you were up, last 14 days.")
                .font(Typography.footnote)
                .foregroundStyle(Palette.textSecondary)
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.metric)
    }

    private func text(for insight: Insight) -> LocalizedStringKey {
        switch insight {
        case .faster(let seconds): "You got up \(Self.format(seconds)) faster than the week before."
        case .slower(let seconds): "Mornings took \(Self.format(seconds)) longer than the week before. A little more sleep may help."
        case .firstRing(let count, let total): "Up on the first ring \(count) of \(total) times this week."
        case .steady(let minutes, let time):
            "Steady: always within \(minutes) minutes of \(ClockTime.formatted(time))."
        case .gettingStarted: "A few more mornings, and you’ll see a pattern here."
        }
    }

    @ViewBuilder
    private func timeToGetUp(_ points: [DayPoint]) -> some View {
        if points.contains(where: { $0.minutesToGetUp != nil }) {
            Chart(points) { point in
                if let minutes = point.minutesToGetUp {
                    BarMark(x: .value("Day", point.day, unit: .day), y: .value("Minutes", minutes), width: .ratio(0.55))
                        .foregroundStyle(Palette.success)
                        .clipShape(.capsule)
                }
            }
            .chartXScale(domain: domain)
            .chartXAxis { dayAxis }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Palette.rule)
                    AxisValueLabel {
                        if let minutes = value.as(Double.self) { Text("\(minutes.formatted(.number.locale(.app))) min") }
                    }
                    .foregroundStyle(Palette.textSecondary)
                }
            }
        } else {
            Text("From your next wake-up on, you’ll see here how long it takes you to get up.")
                .font(Typography.detail)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func wakeUpTime(_ points: [DayPoint]) -> some View {
        Chart(points) { point in
            LineMark(x: .value("Day", point.day, unit: .day), y: .value("Time", point.timeOfDay))
                .foregroundStyle(Palette.success.opacity(0.35))
                .interpolationMethod(.monotone)
            PointMark(x: .value("Day", point.day, unit: .day), y: .value("Time", point.timeOfDay))
                .foregroundStyle(Palette.success)
                .symbolSize(70)
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: .automatic(includesZero: false, reversed: true))
        .chartXAxis { dayAxis }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) {
                AxisGridLine().foregroundStyle(Palette.rule)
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

    private func missions(_ summary: InsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("How you brought Pebble back").font(Typography.headline).padding(.bottom, Spacing.s)
            ForEach(summary.missions) { stat in
                SheetRow(Text(stat.mission.title)) {
                    Text(verbatim: "\(stat.count) × \(Self.format(stat.averageSeconds))")
                        .font(Typography.callout.monospacedDigit())
                        .foregroundStyle(Palette.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: - Formatting

    private static func format(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded()).formatted(
            .units(allowed: [.minutes, .seconds], width: .narrow, maximumUnitCount: 2).locale(.app)
        )
    }
}

/// The water the raft floats in, also behind the clock and above the scrolled content.
private struct SeaBackground: View {
    @Environment(\.seaPlace) private var place
    @Environment(\.colorScheme) private var colorScheme

    var body: some View { place.swatch(isDark: colorScheme == .dark).sea.ignoresSafeArea() }
}
