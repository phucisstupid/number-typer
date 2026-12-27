import Foundation

enum Separator: Int, CaseIterable {
    case space, newline, comma, none
    var title: String { ["Space", "New line", "Comma", "None"][rawValue] }
    var string: String { [" ", "\n", ", ", ""][rawValue] }
}

struct NumberRun {
    static let defaultFrom = "0"
    static let defaultTo = "9999"
    static let defaultRate = 8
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

    var duration: String {
        let seconds = (count + rate - 1) / rate
        if seconds >= 3600 { return "\(seconds / 3600)h \(seconds % 3600 / 60)m" }
        if seconds >= 60 { return "\(seconds / 60)m \(seconds % 60)s" }
        return "\(seconds)s"
    }
}

// Both destinations use the same cadence. Divide one number's time evenly
// over its actual keys, including any separator before the number.
struct KeystrokeStream {
    let run: NumberRun
    private var keys: [UInt16]
    private var offset = 0
    private(set) var completed = 0

    init(_ run: NumberRun) {
        self.run = run
        keys = Array(run.chunk(0).utf16)
    }

    var current: UInt16? { completed == run.count ? nil : keys[offset] }
    var isPartial: Bool { offset != 0 }
    var progress: Double {
        (Double(completed) + Double(offset) / Double(keys.count)) / Double(run.count)
    }

    // Return the fraction of a number to wait before the next key.
    mutating func advance() -> Double {
        let fraction = 1.0 / Double(keys.count)
        offset += 1
        if offset == keys.count {
            completed += 1
            offset = 0
            if completed < run.count { keys = Array(run.chunk(completed).utf16) }
        }
        return fraction
    }
}
