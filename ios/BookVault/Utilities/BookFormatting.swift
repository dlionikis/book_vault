import Foundation

enum BookFormatting {
    static func bookCount(_ count: Int) -> String {
        String(localized: "\(count) books", table: "BookCounts")
    }

    static func runtime(minutes: Int, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(Double(minutes) * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide).locale(locale))
    }
}
