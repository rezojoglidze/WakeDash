import AppIntents
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem
import WidgetKit

struct NextAlarmEntry: TimelineEntry {
    var date: Date
    var board: WidgetBoard

    var ring: WidgetBoard.Ring? { board.next(after: date) }
    var locale: Locale { board.locale }
}

struct NextAlarmProvider: TimelineProvider {
    private var board: WidgetBoard { WidgetBoardStore.defaults.flatMap(WidgetBoardStore.load) ?? WidgetBoard() }

    func placeholder(in context: Context) -> NextAlarmEntry { .example }

    func getSnapshot(in context: Context, completion: @escaping (NextAlarmEntry) -> Void) {
        completion(context.isPreview && board.rings.isEmpty ? .example : NextAlarmEntry(date: .now, board: board))
    }

    /// One entry now and one after every ring. The app sends a new board whenever something changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<NextAlarmEntry>) -> Void) {
        let board = board
        let midnights = (1...7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: .now)) }
        // "Tomorrow" becomes "today" at midnight.
        let dates = ([.now] + board.rings.map(\.date) + midnights).sorted()
        completion(Timeline(entries: dates.map { NextAlarmEntry(date: $0, board: board) }, policy: .atEnd))
    }
}

extension NextAlarmEntry {
    static var example: NextAlarmEntry {
        let next = Calendar.current.nextDate(after: .now, matching: DateComponents(hour: 7, minute: 0), matchingPolicy: .nextTime)
        return NextAlarmEntry(date: .now, board: WidgetBoard(
            rings: [.init(alarmID: UUID(), date: next ?? .now, label: "Gym", isRepeating: true)]
        ))
    }
}

struct NextAlarmWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextAlarm", provider: NextAlarmProvider()) { entry in
            NextAlarmView(entry: entry)
                .environment(\.seaPlace, SeaPlace(rawValue: entry.board.place) ?? .bay)
                .environment(\.locale, entry.locale)
        }
        .configurationDisplayName("Next alarm")
        .description("How long Pebble can drift.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

private struct NextAlarmView: View {
    let entry: NextAlarmEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .systemMedium: medium
        default: small
        }
    }

    private var clock: String {
        entry.ring.map { ClockTime.formatted($0.date, locale: entry.locale) } ?? "–"
    }

    /// Today and tomorrow go without saying at night, everything later doesn't.
    private var day: String? {
        guard let ring = entry.ring, ring.date.timeIntervalSince(entry.date) > 24 * 3600 else { return nil }
        return ring.date.formatted(.dateTime.weekday(.wide).locale(entry.locale))
    }

    private var caption: String {
        guard let ring = entry.ring else { return String(app: "No alarm is set", locale: entry.locale) }
        return [day, ring.label.isEmpty ? nil : ring.label].compactMap(\.self).joined(separator: ", ")
    }

    private var bedtime: String? {
        entry.ring.map { ring in
            String(
                app: "Drift off at \(ClockTime.formatted(entry.board.bedtime(for: ring), locale: entry.locale))", locale: entry.locale
            )
        }
    }

    // MARK: - Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            bigTime(40)
            Text(caption.isEmpty ? bedtime ?? "" : caption).font(Typography.fixed(15)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 15)
        .padding(.top, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) { SeaPicture(face: face, pebble: 0.72, x: 0.54, water: 0.2) }
        .overlay(alignment: .bottom) { tintedWave }
        .accessibilityElement(children: .combine)
    }

    private var medium: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                bigTime(46)
                Text(caption.isEmpty ? bedtime ?? "" : caption).font(Typography.fixed(16)).lineLimit(1).minimumScaleFactor(0.7)
                if !caption.isEmpty, let bedtime { Text(bedtime).font(Typography.fixed(14, .regular)).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let ring = entry.ring, ring.isRepeating {
                Button(intent: SkipOnceIntent(alarmID: ring.alarmID)) {
                    Text("Skip once")
                        .font(Typography.fixed(16, .semibold))
                        .foregroundStyle(Palette.text)
                        .padding(.horizontal, 15)
                        .frame(height: 44)
                        .background(Palette.canvas, in: .rect(cornerRadius: 15))
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 17)
        .padding(.top, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) { SeaPicture(face: face, pebble: 0.4, x: 0.74, water: 0.2) }
        .overlay(alignment: .bottom) { tintedWave }
    }

    private var face: PebbleFace { entry.ring == nil ? .oneEye : .asleep }

    private func bigTime(_ size: CGFloat) -> some View {
        Group {
            if let ring = entry.ring { BigTime(ring.date, size: size) } else { Text(verbatim: "–").font(Typography.numerals(size)) }
        }
        .dynamicTypeSize(.large)
        .contentTransition(.numericText())
        .widgetAccentable()
    }

    /// Without the picture behind it (tinted icons, StandBy at night) a wave still tells whose time this is.
    @ViewBuilder
    private var tintedWave: some View {
        if renderingMode != .fullColor {
            WaterShape(wavelength: 74, amplitude: 4).frame(height: 26).opacity(0.35).widgetAccentable()
        }
    }

    // MARK: - Lock Screen

    private var inline: some View {
        Label {
            Text(entry.ring == nil ? caption : "\(clock) \(caption)")
        } icon: {
            Image(systemName: "alarm")
        }
        .containerBackground(.clear, for: .widget)
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            WaterShape(wavelength: 34, amplitude: 3).frame(height: 20).frame(maxHeight: .infinity, alignment: .bottom).opacity(0.8)
            Text(entry.ring.map { $0.date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute().locale(entry.locale)) } ?? "–")
                .font(Typography.fixed(20, .semibold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .offset(y: -5)
                .widgetAccentable()
        }
        .clipShape(.circle)
        .containerBackground(.clear, for: .widget)
        .accessibilityElement()
        .accessibilityLabel("Next alarm \(clock)")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: "\(clock) \(caption)").font(Typography.fixed(17, .semibold)).lineLimit(1).minimumScaleFactor(0.7).widgetAccentable()
            if let bedtime { Text(bedtime).font(Typography.fixed(15)).lineLimit(1).minimumScaleFactor(0.7) }
            WaveLine().stroke(style: .init(lineWidth: 3, lineCap: .round)).frame(height: 9).padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(.clear, for: .widget)
        .accessibilityElement(children: .combine)
    }
}

private nonisolated struct WaveLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            for x in stride(from: CGFloat(0), through: rect.width, by: 2) {
                path.addLine(to: CGPoint(x: rect.minX + x, y: rect.midY + sin(x / 24 * 2 * .pi) * 3))
            }
        }
    }
}

#Preview(as: .systemMedium) {
    NextAlarmWidget()
} timeline: {
    NextAlarmEntry.example
    NextAlarmEntry(date: .now, board: WidgetBoard())
}
