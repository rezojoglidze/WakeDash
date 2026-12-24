import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Shells open for a moment. The ones with a pearl have to be found again.
struct PearlsView: View {
    let model: ChallengeViewModel
    let memory: MemoryMission

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var hasRisen = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(instruction)
                .font(Typography.hero)
                .kerning(-0.8)
                .lineHeight(.multiple(factor: 1.1))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                .contentTransition(.opacity)
                .animation(Motion.respecting(reduceMotion, Motion.step), value: memory.phase)
                .accessibilityAddTraits(.isHeader)
            grid
                .modifier(ShakeEffect(count: reduceMotion ? 0 : model.mistakeTick))
                .animation(.linear(duration: 0.4), value: model.mistakeTick)
            if memory.waitsForUser, memory.phase == .showing {
                Button("I've got it") { memory.startAnswering() }.buttonStyle(SeaButtonStyle(.amber))
            }
            Spacer(minLength: 0)
            Text("\(memory.found.count) of \(memory.round.tiles.count) pearls")
                .font(Typography.headline)
                .contentTransition(.numericText())
                .opacity(memory.phase == .showing ? 0 : 1)
                .padding(.bottom, Spacing.xxs)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.top, 40)
        .onAppear {
            memory.waitsForUser = voiceOver
            memory.show()
            withAnimation { hasRisen = true }
        }
        .onChange(of: memory.lit) { _, lit in
            guard memory.waitsForUser, !lit.isEmpty else { return }
            AccessibilityNotification.Announcement(memory.spokenTiles).post()
        }
        .sensoryFeedback(.selection, trigger: memory.lit)
        .sensoryFeedback(.impact(weight: .medium), trigger: memory.found) { _, new in !new.isEmpty }
    }

    private var instruction: LocalizedStringKey {
        switch (memory.phase, memory.round.inOrder) {
        case (.showing, true): "Watch the order\nof the pearls."
        case (.showing, false): "Remember\nthe pearls."
        case (.answering, true): "Open them in\nthe same order."
        case (.answering, false): "Where were\nthe pearls?"
        case (.judged, _): memory.wrongTile == nil ? "You found\nthem all." : "Empty.\nHere are new ones."
        }
    }

    private var grid: some View {
        let side = memory.round.side
        return Grid(horizontalSpacing: side > 3 ? 8 : 12, verticalSpacing: side > 3 ? 8 : 12) {
            ForEach(0..<side, id: \.self) { row in
                GridRow {
                    ForEach(0..<side, id: \.self) { column in shell(row * side + column) }
                }
            }
        }
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity)
    }

    private func inside(_ index: Int) -> ShellView.Inside {
        if memory.wrongTile == index { return .empty }
        if let place = memory.found.firstIndex(of: index) { return .pearl(memory.round.inOrder ? place + 1 : nil) }
        return memory.lit.contains(index) ? .pearl(nil) : .closed
    }

    private func shell(_ index: Int) -> some View {
        let isOpen = memory.lit.contains(index) || memory.found.contains(index)
        let isWrong = memory.wrongTile == index
        return Button { Task.immediate { await model.tapTile(index) } } label: {
            ShellView(inside(index), color: .at(index * 2 + index / memory.round.side))
                .padding(memory.round.side > 3 ? 8 : 12)
                .frame(maxWidth: .infinity)
                .background(
                    isWrong ? Color(red: 0.48, green: 0.23, blue: 0.2) : Palette.inTheSea,
                    in: .rect(cornerRadius: memory.round.side > 3 ? 18 : 28)
                )
        }
        .buttonStyle(PressableStyle())
        .allowsHitTesting(memory.phase == .answering)
        // They come up from the seabed, one after the other.
        .offset(y: hasRisen || reduceMotion ? 0 : 560)
        .animation(
            Motion.respecting(reduceMotion, .spring(duration: 0.8, bounce: 0.2).delay(Double(index) * 0.04)), value: hasRisen
        )
        .accessibilityLabel(memory.position(index))
        .accessibilityValue(isOpen ? Text("Pearl") : Text(verbatim: ""))
    }
}
