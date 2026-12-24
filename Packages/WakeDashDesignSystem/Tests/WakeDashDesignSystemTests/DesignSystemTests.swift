import SwiftUI
import Testing
import UIKit
@testable import WakeDashDesignSystem

/// On the main actor, as in the app: SwiftUI's color cache crashes when several threads resolve colors at once.
@MainActor
struct DesignSystemTests {
    @Test(arguments: Typography.Weight.allCases)
    func everyWeightOfTheTypefaceIsAvailable(weight: Typography.Weight) {
        #expect(BrandFont.register())
        #expect(UIFont(name: weight.rawValue, size: 17)?.familyName == "Rethink Sans")
    }

    /// iOS would fall back to a typeface without a medium and a semibold.
    @Test(arguments: Typography.Weight.allCases)
    func theTypefaceHasGeorgianLetters(weight: Typography.Weight) throws {
        #expect(BrandFont.register())
        let font = try #require(UIFont(name: weight.rawValue, size: 17))
        let letters = Array("აბგდევზთიკლმნოპჟრსტუფქღყშჩცძწჭხჯჰ„“₾".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: letters.count)
        #expect(CTFontGetGlyphsForCharacters(font as CTFont, letters, &glyphs, letters.count))
    }

    @Test
    func outlinesAreReadAsTheyWereDrawn() {
        let path = Path(outline: "M10 20L30 20H50V40C50 60 30 60 30 40Q20 30 10 40Z")
        #expect(path.boundingRect.minX == 10)
        #expect(path.boundingRect.maxX == 50)
        #expect(path.contains(CGPoint(x: 40, y: 35)))
        #expect(!path.contains(CGPoint(x: 5, y: 5)))
    }

    /// White text sits on the water in every place, by day and by night.
    @Test(arguments: SeaPlace.allCases, [SeaLight.night, SeaLight.beforeDawn, SeaLight.ringing, SeaLight.dawn, SeaLight.day])
    func textOnTheSeaIsReadable(place: SeaPlace, light: Double) {
        let colors = SeaColors(light: light, place: place)
        #expect(contrast(Palette.onSea, colors.sea) >= 4.5)
        #expect(contrast(Palette.onSeaSecondary, colors.deep) >= 4.5)
    }

    @Test(arguments: SeaPlace.allCases, [SeaLight.night, SeaLight.beforeDawn, SeaLight.ringing, SeaLight.dawn, SeaLight.day])
    func textOnTheSkyIsReadable(place: SeaPlace, light: Double) {
        #expect(contrast(SeaLight.ink(light), SeaColors(light: light, place: place).sky) >= 4.5)
    }

    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func interfaceTextIsReadable(style: UIUserInterfaceStyle) {
        for (text, background) in [
            (Palette.text, Palette.canvas), (Palette.textSecondary, Palette.canvas), (Palette.textSecondary, Palette.raised),
            (Palette.danger, Palette.canvas), (Palette.success, Palette.canvas),
        ] where !(style == .dark && text == Palette.success) {
            #expect(contrast(text, background, style) >= 4.5)
        }
    }

    @Test
    func theDayGoesThroughEveryLight() {
        #expect(SeaLight.at(minutes: 3 * 60) == SeaLight.night)
        #expect(SeaLight.at(minutes: 12 * 60) == SeaLight.day)
        #expect(SeaLight.at(minutes: 23.5 * 60) == SeaLight.night)
        let morning = stride(from: 300.0, through: 540, by: 5).map(SeaLight.at(minutes:))
        #expect(morning == morning.sorted())
    }

    /// A flick has to stay close to the time it started from.
    @Test
    func aFlickTurnsTheWheelOnlyAFewRows() {
        let row: CGFloat = 64
        #expect(CalmTurn.rest(released: 10 * row + 20, projected: 10 * row + 20, rowHeight: row) == 10 * row)
        #expect(CalmTurn.rest(released: 10 * row, projected: 14 * row, rowHeight: row) == 11 * row)
        #expect(CalmTurn.rest(released: 10 * row, projected: 200 * row, rowHeight: row) == 14 * row)
        #expect(CalmTurn.rest(released: 10 * row, projected: -200 * row, rowHeight: row) == 6 * row)
    }

    @Test
    func anExactMinuteFindsItsPlaceOnTheWheel() {
        #expect(TimeWheel.minutes(with: nil) == [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55])
        #expect(TimeWheel.minutes(with: 50) == TimeWheel.minutes(with: nil))
        #expect(TimeWheel.minutes(with: 52).suffix(3) == [50, 52, 55])
    }

    @Test
    func theRollEndsWhereItBegan() {
        #expect(SeaPainter.rollPosition(0) == (0, 0))
        #expect(SeaPainter.rollPosition(1) == (0, 0))
        #expect(SeaPainter.rollPosition(0.52).lift < -100)
        #expect(SeaPainter.rollPosition(0.999).angle == 360)
    }

    private func contrast(_ first: Color, _ second: Color, _ style: UIUserInterfaceStyle = .light) -> Double {
        func luminance(_ color: Color) -> Double {
            var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
                .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            let linear = [red, green, blue].map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let (a, b) = (luminance(first), luminance(second))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
