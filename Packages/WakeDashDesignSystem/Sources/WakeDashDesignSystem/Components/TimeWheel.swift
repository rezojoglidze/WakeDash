import SwiftUI

/// Whether the user's clock has AM and PM.
public enum ClockStyle {
    public static let hasPeriod = Date.now.formatted(Date.FormatStyle(date: .omitted, time: .shortened).attributedStyle)
        .runs.contains { $0.dateField == .amPM }
}

/// The time as two wheels of large digits.
///
/// The numbers themselves are the control: the ones above and below show that they turn, and which step they
/// take. Only the digits turn, so a swipe anywhere else on the screen can never change the time.
public struct TimeWheel: View {
    @Binding var hour: Int
    @Binding var minute: Int
    /// Rolls into place once, which shows a new user what this is without a word.
    let rollsIn: Bool
    let onSettle: () -> Void
    let onTapTime: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// A minute between the five-minute steps. It stays on the wheel, so it can be found again.
    @State private var exactMinute: Int?

    public static let rowHeight: CGFloat = 64
    static let minuteStep = 5

    /// - Parameters:
    ///   - hour: From 0 to 23, also where the clock shows AM and PM.
    ///   - onSettle: A finger turned a wheel, and it has come to rest.
    ///   - onTapTime: The time in the middle was tapped.
    public init(
        hour: Binding<Int>, minute: Binding<Int>, rollsIn: Bool = false,
        onSettle: @escaping () -> Void = {}, onTapTime: @escaping () -> Void
    ) {
        _hour = hour
        _minute = minute
        self.rollsIn = rollsIn
        self.onSettle = onSettle
        self.onTapTime = onTapTime
        let value = minute.wrappedValue
        _exactMinute = State(initialValue: value.isMultiple(of: Self.minuteStep) ? nil : value)
    }

    public var body: some View {
        HStack(spacing: 0) {
            WheelColumn(
                values: Array(0..<24), selection: $hour, edge: .trailing, rollsIn: rollsIn ? 3 : 0, label: Self.hourLabel,
                spoken: Self.spokenHour, onSettle: onSettle, onTapMiddle: onTapTime
            )
            .frame(maxWidth: 116)
            .accessibilityLabel("Hour")
            Text(verbatim: ":")
                .font(Typography.numerals(WheelColumn.fontSize))
                .offset(y: -6)
                .padding(.horizontal, 3)
                .accessibilityHidden(true)
            WheelColumn(
                values: Self.minutes(with: exactMinute), selection: $minute, edge: .leading, rollsIn: rollsIn ? 5 : 0,
                label: { $0.formatted(.number.precision(.integerLength(2))) }, spoken: { $0.formatted() },
                onSettle: onSettle, onTapMiddle: onTapTime
            )
            // Another set of rows is another wheel.
            .id(exactMinute)
            .frame(maxWidth: 116)
            .accessibilityLabel("Minutes")
            if ClockStyle.hasPeriod {
                Spacer(minLength: Spacing.xs)
                PeriodSwitch(hour: $hour)
            }
        }
        .padding(.horizontal, ClockStyle.hasPeriod ? Spacing.xs : 0)
        .frame(maxWidth: .infinity)
        .background {
            // The window the numbers turn behind, as on every wheel of the system.
            RoundedRectangle(cornerRadius: Radius.control).fill(.primary.opacity(0.09)).frame(height: Self.rowHeight + 8)
        }
        .frame(height: Self.rowHeight * 3)
        .onChange(of: minute) { _, minute in
            if !Self.minutes(with: exactMinute).contains(minute) { exactMinute = minute }
        }
    }

    /// The rows of the minute wheel.
    static func minutes(with exact: Int?) -> [Int] {
        let steps = Array(stride(from: 0, to: 60, by: minuteStep))
        guard let exact, !steps.contains(exact) else { return steps }
        return (steps + [exact]).sorted()
    }

    static func hourLabel(_ hour: Int) -> String {
        guard ClockStyle.hasPeriod else { return hour.formatted(.number.precision(.integerLength(2))) }
        return (hour % 12 == 0 ? 12 : hour % 12).formatted()
    }

    private static func spokenHour(_ hour: Int) -> String {
        guard ClockStyle.hasPeriod else { return hour.formatted() }
        return "\(hourLabel(hour)) \(hour < 12 ? Calendar.current.amSymbol : Calendar.current.pmSymbol)"
    }
}

/// Both halves of the day in sight, so the wrong one is noticed.
public struct PeriodSwitch: View {
    @Binding var hour: Int

    public init(hour: Binding<Int>) { _hour = hour }

    public var body: some View {
        VStack(spacing: 0) {
            half(Calendar.current.amSymbol, isOn: hour < 12, alignment: .bottom) { if hour >= 12 { hour -= 12 } }
            half(Calendar.current.pmSymbol, isOn: hour >= 12, alignment: .top) { if hour < 12 { hour += 12 } }
        }
        .sensoryFeedback(.selection, trigger: hour < 12)
    }

    /// Small enough for the window of the wheel, but with room for a finger beyond it.
    private func half(_ symbol: String, isOn: Bool, alignment: Alignment, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(Typography.fixed(17, .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(isOn ? Palette.onAccent : Palette.text)
                .frame(width: 56, height: 31)
                .background { if isOn { RoundedRectangle(cornerRadius: 12).fill(Palette.accent) } }
                .frame(width: 60, height: 46, alignment: alignment)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(Motion.press, value: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// One endless wheel. A row of 64 points is one step, so a finger never flies past what it wants.
private struct WheelColumn: View {
    let values: [Int]
    @Binding var selection: Int
    /// Where the digits line up: next to the colon.
    let edge: HorizontalEdge
    /// How many rows it turns into place when it appears.
    let rollsIn: Int
    let label: (Int) -> String
    let spoken: (Int) -> String
    let onSettle: () -> Void
    let onTapMiddle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position: ScrollPosition
    @State private var middle: Int
    private let start: Int
    /// Only a finger changes the time. Rolling in or following the time from outside must not.
    @State private var isTurnedByFinger = false
    @State private var isAtRest = true
    @State private var hasRolledIn = false

    static let fontSize: CGFloat = 80
    /// Enough to never reach an end.
    private static let turns = 61

    init(
        values: [Int], selection: Binding<Int>, edge: HorizontalEdge, rollsIn: Int, label: @escaping (Int) -> String,
        spoken: @escaping (Int) -> String, onSettle: @escaping () -> Void, onTapMiddle: @escaping () -> Void
    ) {
        self.values = values
        _selection = selection
        self.edge = edge
        self.rollsIn = rollsIn
        self.label = label
        self.spoken = spoken
        self.onSettle = onSettle
        self.onTapMiddle = onTapMiddle
        let start = values.count * (Self.turns / 2) + (values.firstIndex(of: selection.wrappedValue) ?? 0) - rollsIn
        self.start = start
        _middle = State(initialValue: start)
        _position = State(initialValue: ScrollPosition(id: start, anchor: .center))
    }

    private func value(at row: Int) -> Int { values[(row % values.count + values.count) % values.count] }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<values.count * Self.turns, id: \.self) { row in
                    digits(row)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .contentMargins(.vertical, TimeWheel.rowHeight, for: .scrollContent)
        .scrollPosition($position, anchor: .center)
        .scrollTargetBehavior(CalmTurn(rowHeight: TimeWheel.rowHeight))
        .frame(height: TimeWheel.rowHeight * 3)
        .clipped()
        .contentShape(.rect)
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                    .init(color: .black, location: 0.8), .init(color: .clear, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .onScrollPhaseChange { old, new in
            isAtRest = new == .idle
            if new == .tracking || new == .interacting { isTurnedByFinger = true }
            guard new == .idle, old != .idle else { return }
            if isTurnedByFinger { onSettle() }
            isTurnedByFinger = false
            settle(on: selection, animated: true)
        }
        .onScrollGeometryChange(for: Int.self) { geometry in
            Int((geometry.visibleRect.midY / TimeWheel.rowHeight - 0.5).rounded())
        } action: { _, row in
            middle = row
            if isTurnedByFinger {
                if value(at: row) != selection { selection = value(at: row) }
            } else if isAtRest, hasRolledIn {
                // The first layout can place it a row off, and the wheel must never show another time than is set.
                settle(on: selection, animated: false)
            }
        }
        .onChange(of: selection) { if !isTurnedByFinger { settle(on: selection, animated: true) } }
        .task { await rollIn() }
        .sensoryFeedback(.selection, trigger: selection) { _, _ in isTurnedByFinger }
        .accessibilityElement(children: .ignore)
        // What the wheel shows, not what is stored, so that a test would notice a difference.
        .accessibilityValue(spoken(value(at: middle)))
        .accessibilityAdjustableAction { direction in
            let index = values.firstIndex(of: selection) ?? 0
            selection = value(at: index + (direction == .increment ? 1 : -1))
        }
        .accessibilityAction { onTapMiddle() }
    }

    private func digits(_ row: Int) -> some View {
        let anchor: UnitPoint = edge == .leading ? .leading : .trailing
        return Text(label(value(at: row)))
            .font(Typography.numerals(Self.fontSize))
            .kerning(-3)
            .lineLimit(1)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: edge == .leading ? .leading : .trailing)
            .frame(height: TimeWheel.rowHeight)
            .contentShape(.rect)
            .visualEffect { content, proxy in
                let middle = proxy.bounds(of: .scrollView(axis: .vertical))?.midY ?? proxy.size.height / 2
                let distance = min(abs(middle - proxy.size.height / 2) / proxy.size.height, 1)
                return content.scaleEffect(1 - 0.46 * distance, anchor: anchor).opacity(1 - 0.45 * distance)
            }
            .onTapGesture { tap(row) }
    }

    /// The numbers are the plus and the minus: a tap goes to the one that was tapped.
    private func tap(_ row: Int) {
        guard row != middle else { return onTapMiddle() }
        withAnimation(Motion.respecting(reduceMotion, Motion.step)) { position.scrollTo(id: row, anchor: .center) }
        selection = value(at: row)
        onSettle()
    }

    /// Turns to a value, the shorter way round.
    private func settle(on target: Int, animated: Bool) {
        guard value(at: middle) != target, let index = values.firstIndex(of: target) else { return }
        var rows = (index - middle % values.count) % values.count
        if rows > values.count / 2 { rows -= values.count }
        if rows < -values.count / 2 { rows += values.count }
        // Half a day away the hours look the same, so there is nothing to see.
        let isVisible = animated && label(value(at: middle)) != label(target)
        withAnimation(isVisible ? Motion.respecting(reduceMotion, Motion.step) : nil) {
            position.scrollTo(id: middle + rows, anchor: .center)
        }
    }

    private func rollIn() async {
        defer { hasRolledIn = true }
        guard rollsIn > 0, !reduceMotion else { return settle(on: selection, animated: false) }
        do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
        guard !isTurnedByFinger else { return }
        withAnimation(.smooth(duration: 1)) {
            position.scrollTo(id: start + rollsIn, anchor: .center)
        }
    }
}

/// Comes to rest exactly on a row, and soon.
///
/// The system would let a flick run for most of a day. Finding a time is about stopping, not about speed, so a
/// flick turns a few rows at most.
struct CalmTurn: ScrollTargetBehavior {
    let rowHeight: CGFloat

    /// How much of the system's run-out is left, and where it ends.
    private static let momentum = 0.3
    private static let maxRows: CGFloat = 4
    /// How far the system lets a flick run, for a speed in points per millisecond.
    private static let runOut = 499.0

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let projected = target.rect.minY
        let released = projected - context.velocity.dy * Self.runOut
        target.rect.origin.y = Self.rest(released: released, projected: projected, rowHeight: rowHeight)
    }

    static func rest(released: CGFloat, projected: CGFloat, rowHeight: CGFloat) -> CGFloat {
        let reach = maxRows * rowHeight
        let extra = min(max((projected - released) * momentum, -reach), reach)
        return ((released + extra) / rowHeight).rounded() * rowHeight
    }
}
