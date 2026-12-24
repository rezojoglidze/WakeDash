import SwiftUI

/// A small window to one of the places Pebble can float in.
public struct PlaceCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let place: SeaPlace
    let isSelected: Bool

    public init(place: SeaPlace, isSelected: Bool) {
        self.place = place
        self.isSelected = isSelected
    }

    public var body: some View {
        // Always by day, when the places differ most.
        let colors = place.swatch(isDark: false)
        VStack(spacing: Spacing.xs) {
            ZStack(alignment: .bottom) {
                colors.sky
                PebbleHead(isAlive: isSelected).padding(.horizontal, 10).offset(y: 4)
                WaterShape(wavelength: 34, amplitude: 4).fill(colors.sea).frame(height: 24)
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 16))
            Text(place.title).font(Typography.headline).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(Palette.text)
        .padding(10)
        .background(Palette.canvas, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card).strokeBorder(isSelected ? Palette.accent : .clear, lineWidth: 3)
        }
        .contentShape(.rect)
    }
}
