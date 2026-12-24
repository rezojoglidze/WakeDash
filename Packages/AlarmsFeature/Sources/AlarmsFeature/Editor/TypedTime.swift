/// A time as it is typed, digit by digit. Every step is already a time: 6 is 6:00, 65 is 6:50, 652 is 6:52.
struct TypedTime: Equatable {
    /// Whether 1 to 12 mean the half of the day that is chosen, instead of the morning.
    let hasPeriod: Bool
    private(set) var digits: [Int] = []

    init(hasPeriod: Bool) { self.hasPeriod = hasPeriod }

    /// - Returns: `false` if there is no such time, and nothing was added.
    @discardableResult
    mutating func add(_ digit: Int) -> Bool {
        // A complete time is followed by a new one, not by an error.
        let next = digits.count == 4 ? [digit] : digits + [digit]
        guard clock(next) != nil else { return false }
        digits = next
        return true
    }

    mutating func deleteLast() {
        if !digits.isEmpty { digits.removeLast() }
    }

    /// Minutes after midnight, or `nil` before the first digit.
    func minutes(isAfternoon: Bool) -> Int? {
        guard let (hour, minute) = clock(digits) else { return nil }
        // 0 and 13 to 23 can only be meant one way.
        guard hasPeriod, (1...12).contains(hour) else { return hour * 60 + minute }
        return (hour % 12 + (isAfternoon ? 12 : 0)) * 60 + minute
    }

    /// The hour first, and what is left is the minutes. "123" is 1:23, because 12:30 would have a fourth digit.
    private func clock(_ digits: [Int]) -> (hour: Int, minute: Int)? {
        switch digits.count {
        case 1: return (digits[0], 0)
        case 2:
            let hour = digits[0] * 10 + digits[1]
            // On a clock with AM and PM, 13 is on the way to 1:30.
            if hour <= (hasPeriod ? 12 : 23) { return (hour, 0) }
            if digits[1] < 6 { return (digits[0], digits[1] * 10) }
            return hour < 24 ? (hour, 0) : nil
        case 3:
            if digits[1] < 6 { return (digits[0], digits[1] * 10 + digits[2]) }
            let hour = digits[0] * 10 + digits[1]
            return hour < 24 && digits[2] < 6 ? (hour, digits[2] * 10) : nil
        case 4:
            let (hour, minute) = (digits[0] * 10 + digits[1], digits[2] * 10 + digits[3])
            return hour < 24 && minute < 60 ? (hour, minute) : nil
        default: return nil
        }
    }
}
