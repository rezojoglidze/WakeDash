import SwiftUI

/// A row of choices of which one is taken.
public struct ChoiceBar<Value: Hashable, Label: View>: View {
    @Binding var selection: Value
    let values: [Value]
    let label: (Value) -> Label

    public init(selection: Binding<Value>, values: [Value], @ViewBuilder label: @escaping (Value) -> Label) {
        _selection = selection
        self.values = values
        self.label = label
    }

    public var body: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(values, id: \.self) { value in
                let isOn = value == selection
                Button { selection = value } label: {
                    label(value)
                        .font(Typography.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(isOn ? Palette.onAccent : Palette.text)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background { if isOn { RoundedRectangle(cornerRadius: 17).fill(Palette.accent) } }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(Spacing.xxs)
        .background(Palette.raised, in: .rect(cornerRadius: Radius.control))
        .animation(Motion.press, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A line of a sheet: a title, what it means, and its control.
public struct SheetRow<Control: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: Text
    let detail: Text?
    let control: Control

    public init(_ title: Text, detail: Text? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    public var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs)) : AnyLayout(HStackLayout(spacing: Spacing.s))
        VStack(spacing: 0) {
            Rectangle().fill(Palette.rule).frame(height: 1.5)
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    title.font(Typography.headline).foregroundStyle(Palette.text)
                    if let detail { detail.font(Typography.footnote).foregroundStyle(Palette.textSecondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                control
            }
            .padding(.vertical, 10)
            .frame(minHeight: 60)
        }
    }
}

extension SheetRow where Control == EmptyView {
    public init(_ title: Text, detail: Text? = nil) {
        self.init(title, detail: detail) { EmptyView() }
    }
}

/// How many of a few steps are done.
public struct StepDots: View {
    let done: Int
    let total: Int

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }

    public var body: some View {
        HStack(spacing: total > 5 ? 5 : 8) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index < done ? Palette.amber : .clear)
                    .strokeBorder(Palette.amber, lineWidth: 2.5)
                    .frame(width: total > 5 ? 16 : 28, height: total > 5 ? 14 : 18)
            }
        }
        .animation(Motion.step, value: done)
        .accessibilityElement()
        .accessibilityLabel("\(done) of \(total) done")
    }
}

/// A clock time with small letters for AM and PM, where the user's locale has them.
public struct BigTime: View {
    @ScaledMetric(relativeTo: .largeTitle) private var scale = 1.0
    @Environment(\.locale) private var locale
    let date: Date
    let size: CGFloat

    /// - Parameter date: Only the time of day is shown.
    public init(_ date: Date, size: CGFloat) {
        self.date = date
        self.size = size
    }

    public var body: some View {
        // Large already: it grows with Dynamic Type, but not beyond the screen.
        let size = size * min(scale, 1.25)
        Text(styled(size))
            .kerning(-size * 0.04)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(.numericText())
            .accessibilityLabel(Text(date, format: Date.FormatStyle(date: .omitted, time: .shortened)))
    }

    private func styled(_ size: CGFloat) -> AttributedString {
        var text = date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale).attributedStyle)
        for run in text.runs {
            // Everything but the digits is small, also the space in between.
            let isPeriod = run.dateField == .amPM || text[run.range].characters.allSatisfy(\.isWhitespace)
            text[run.range].font = isPeriod ? Typography.fixed(max(size * 0.23, 14), .medium) : Typography.numerals(size)
            if isPeriod { text[run.range].kern = 0 }
        }
        return text
    }
}

/// A horizontal shake driven by an incrementing counter.
public struct ShakeEffect: GeometryEffect {
    public var animatableData: CGFloat

    public init(count: Int) { animatableData = CGFloat(count) }

    public func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// Fills the screen when there is room and scrolls when large text needs more.
public struct FittingScroll<Content: View>: View {
    @ViewBuilder let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
