import Foundation

enum Separator: Int, CaseIterable {
    case space, newline, comma, none
    var title: String { ["Space", "New line", "Comma", "None"][rawValue] }
    var string: String { [" ", "\n", ", ", ""][rawValue] }
}

struct NumberRun {
    static let defaultFrom = "0"
    static let defaultTo = "9999"
    static let defaultRate = 20
    static let defaultSeparator = Separator.none

    let start: Int
    let end: Int
    let width: Int
    let separator: Separator
    let rate: Int
    var count: Int { end - start + 1 }

    enum Problem: String, Error {
        case numeric = "Enter whole numbers with up to 12 digits."
        case order = "The end must be at least as large as the start."
        case large = "Choose up to 1,000,000 numbers at a time."
    }

    init(from: String, to: String, digits: Int?, separator: Separator, rate: Int) throws {
        func parse(_ string: String) throws -> Int {
            guard (1...12).contains(string.utf8.count), string.utf8.allSatisfy({ (48...57).contains($0) }),
                  let number = Int(string) else { throw Problem.numeric }
            return number
        }
        let first = try parse(from)
        let last = try parse(to)
        guard last >= first else { throw Problem.order }
        start = first
        end = last
        guard last - start < 1_000_000 else { throw Problem.large }
        width = digits ?? max(from.count, to.count)
        self.separator = separator
        self.rate = rate
    }

    func value(_ index: Int) -> String {
        let s = String(start + index)
        return String(repeating: "0", count: max(0, width - s.count)) + s
    }

    func chunk(_ index: Int) -> String {
        (index == 0 ? "" : separator.string) + value(index)
    }

    func wholeText() -> String {
        var result = ""
        result.reserveCapacity(count * (max(width, String(end).count) + separator.string.count))
        for index in 0..<count { result += chunk(index) }
        return result
    }

    var preview: String {
        let maxSamples = max(width, String(end).count) > 8 ? 3 : 5
        let abbreviated = count > maxSamples
        let items = (0..<(abbreviated ? maxSamples - 2 : count)).map(value)
        let samples = abbreviated ? (items + ["…", value(count - 1)]) : items
        let joiner = separator == .newline ? " ↵ " : separator.string
        return samples.joined(separator: joiner)
    }

    // Spread each number over a fixed number of ticks. At faster speeds
    // one tick can contain multiple individual key-down/key-up pairs.
    var phoneTicks: Int {
        let digits = max(width, String(end).count)
        return min(digits + separator.string.utf16.count, max(1, 100 / rate))
    }

    func interval(phone: Bool) -> TimeInterval {
        1 / Double(rate * (phone ? phoneTicks : 1))
    }

    var duration: String {
        let seconds = (count + rate - 1) / rate
        if seconds >= 3600 { return "\(seconds / 3600)h \(seconds % 3600 / 60)m" }
        if seconds >= 60 { return "\(seconds / 60)m \(seconds % 60)s" }
        return "\(seconds)s"
    }
}
