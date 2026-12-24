import ActivityKit
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem
import WidgetKit

/// Between two rings: how long until Pebble is gone and the alarm is back.
///
/// Opening the app is enough to get to the mission, so the whole activity is the button.
struct DriftActivity: Widget {
    /// The one the other widgets speak.
    private static var locale: Locale { WidgetBoardStore.defaults.flatMap(WidgetBoardStore.load)?.locale ?? .app }

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DriftAttributes.self) { context in
            DriftCard(drift: context.state, isStale: context.isStale)
                .environment(\.seaPlace, SeaPlace(rawValue: context.attributes.place) ?? .bay)
                .environment(\.locale, Self.locale)
                .activityBackgroundTint(nil)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 0) {
                        DriftCountdown(drift: context.state, isStale: context.isStale)
                            .font(Typography.numerals(40))
                            .kerning(-1.5)
                        Text("until it rings again").font(Typography.fixed(15))
                    }
                    .padding(.leading, 6)
                    .environment(\.locale, Self.locale)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    PullBack().padding(.top, 6).environment(\.locale, Self.locale)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    SeaPicture(face: .oneEye, pebble: 0.34, x: DriftCard.place(of: context.state), water: 0.26, isOnBlack: true)
                        .frame(height: 58)
                        .padding(.horizontal, -20)
                        .padding(.bottom, -20)
                }
            } compactLeading: {
                PebbleHead(face: .oneEye, isAlive: false).frame(width: 26)
            } compactTrailing: {
                DriftCountdown(drift: context.state, isStale: context.isStale)
                    .font(Typography.numerals(15, .semibold))
                    .foregroundStyle(Palette.amber)
                    .frame(maxWidth: 46)
            } minimal: {
                PebbleHead(face: .oneEye, isAlive: false).padding(2)
            }
            .keylineTint(Palette.amber)
        }
    }
}

private struct DriftCard: View {
    let drift: Drift
    let isStale: Bool

    /// Further to the edge with every stop. After a few there is hardly anything left to pull.
    static func place(of drift: Drift) -> CGFloat { min(0.68 + 0.05 * CGFloat(drift.stops - 1), 0.88) }

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                DriftCountdown(drift: drift, isStale: isStale).font(Typography.numerals(48)).kerning(-1.8)
                Text(drift.label.isEmpty ? "before it rings again" : "before “\(drift.label)” rings again")
                    .font(Typography.fixed(16))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                PullBack().padding(.top, 10)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Palette.text)
        .padding(18)
        .background { SeaPicture(face: .oneEye, pebble: 0.46, x: Self.place(of: drift), water: 0.24) }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the mission")
    }
}

private struct DriftCountdown: View {
    let drift: Drift
    let isStale: Bool

    var body: some View {
        if isStale {
            Text(verbatim: "0:00")
        } else {
            Text(timerInterval: min(drift.ringsAt, .now)...drift.ringsAt, countsDown: true)
                .multilineTextAlignment(.leading)
        }
    }
}

private struct PullBack: View {
    var body: some View {
        Text("Pull it back")
            .font(Typography.fixed(16, .semibold))
            .foregroundStyle(Palette.onAmber)
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(Palette.amber, in: .rect(cornerRadius: 15))
    }
}
