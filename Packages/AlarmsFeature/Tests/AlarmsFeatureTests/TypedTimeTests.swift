import Testing
@testable import AlarmsFeature

struct TypedTimeTests {
    private func type(_ digits: String, hasPeriod: Bool, isAfternoon: Bool = false) -> String? {
        var typed = TypedTime(hasPeriod: hasPeriod)
        for digit in digits.compactMap(\.wholeNumberValue) { typed.add(digit) }
        return typed.minutes(isAfternoon: isAfternoon).map { "\($0 / 60):\($0 % 60)" }
    }

    /// The time above the keys changes with every digit, so every step has to mean something.
    @Test
    func everyStepOnTheWayIsATime() {
        #expect(type("6", hasPeriod: true) == "6:0")
        #expect(type("65", hasPeriod: true) == "6:50")
        #expect(type("652", hasPeriod: true) == "6:52")
        #expect(type("", hasPeriod: true) == nil)
    }

    @Test(arguments: [("130", "1:30"), ("123", "1:23"), ("1230", "12:30"), ("100", "1:0"), ("1000", "10:0"), ("0705", "7:5")])
    func timesAreReadAsTheyAreMeant(digits: String, time: String) {
        #expect(type(digits, hasPeriod: false) == time)
    }

    @Test
    func theChosenHalfOfTheDayIsKept() {
        #expect(type("130", hasPeriod: true) == "1:30")
        #expect(type("130", hasPeriod: true, isAfternoon: true) == "13:30")
        #expect(type("1230", hasPeriod: true) == "0:30", "12:30 AM is after midnight")
        #expect(type("1230", hasPeriod: true, isAfternoon: true) == "12:30")
        #expect(type("1830", hasPeriod: true) == "18:30", "Can only be meant one way")
    }

    @Test
    func whatIsNoTimeCannotBeTyped() {
        var typed = TypedTime(hasPeriod: false)
        typed.add(1)
        typed.add(2)
        typed.add(3)
        let wasAdded = typed.add(9)
        #expect(wasAdded, "12:39")
        #expect(typed.minutes(isAfternoon: false) == 12 * 60 + 39)
        var wrong = TypedTime(hasPeriod: false)
        wrong.add(7)
        let wasAccepted = wrong.add(8)
        #expect(!wasAccepted, "There is no 7:80 and no 78 o'clock")
        #expect(wrong.digits == [7])
    }

    @Test
    func aFifthDigitStartsANewTime() {
        #expect(type("06457", hasPeriod: false) == "7:0")
        var typed = TypedTime(hasPeriod: false)
        typed.add(6)
        typed.deleteLast()
        typed.deleteLast()
        #expect(typed.digits.isEmpty)
    }
}
