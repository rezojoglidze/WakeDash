import OSLog

extension Logger {
    public static func wakedash(_ category: String) -> Logger {
        Logger(subsystem: "com.joglika.wakedash", category: category)
    }
}
