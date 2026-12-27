import Cocoa
import Carbon.HIToolbox

@main enum KeyboardTests {
    static func checkStream(_ run: NumberRun) {
        var stream = KeystrokeStream(run)
        var received: [UInt16] = []
        var duration = 0.0
        var start = 0.0
        while let unit = stream.current {
            let index = stream.completed
            received.append(unit)
            let interval = stream.advance() / Double(run.rate)
            precondition(interval > 0)
            duration += interval
            if stream.completed != index {
                precondition(!stream.isPartial)
                precondition(abs(duration - start - 1.0 / Double(run.rate)) < 1e-9)
                start = duration
            }
        }
        precondition(stream.completed == run.count && stream.progress == 1)
        precondition(String(decoding: received, as: UTF16.self) == run.wholeText())
    }

    // Exercise the production timer without sending events to any application.
    static func checkSlowdown() throws {
        let run = try NumberRun(from:"0", to:"2", digits:4, separator:.none, rate:20)
        var stream = KeystrokeStream(run)
        let timer = KeyTimer(rate:run.rate)
        var times: [TimeInterval] = []
        var received: [UInt16] = []
        timer.onReady = {
            guard let key = stream.current else { preconditionFailure("Extra timer firing") }
            times.append(ProcessInfo.processInfo.systemUptime)
            received.append(key)
            let fraction = stream.advance()
            precondition(fraction == 0.25)
            guard stream.current != nil else { return }
            timer.wait(fraction)
            // Reduce the speed while a faster key is already scheduled, mid-number.
            if received.count == 3 { timer.changeRate(to: 2) }
            if received.count == 9 { timer.changeRate(to: 10) }
        }
        timer.onReady?()
        let timeout = Date(timeIntervalSinceNow: 5)
        while stream.current != nil && Date() < timeout {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        timer.onReady = nil
        precondition(String(decoding: received, as: UTF16.self) == "000000010002")
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }
        precondition(gaps[2..<8].allSatisfy { $0 >= 0.12 })
        precondition(gaps[8...].allSatisfy { $0 >= 0.023 })
        print("Live 20 → 2 → 10 numbers/sec, key gaps in ms:", gaps.map { Int(($0 * 1000).rounded()) })

        var fired = false
        timer.onReady = { fired = true }
        timer.wait(0.25)
        timer.cancel()
        timer.changeRate(to: 1)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        precondition(!fired)
    }

    static func main() throws {
        for rate in 1...100 {
            for sep in Separator.allCases {
                for width in [1, 5, 12] {
                    try checkStream(NumberRun(from:"0",to:"105",digits:width,separator:sep,rate:rate))
                }
            }
        }
        let defaults = try NumberRun(from:NumberRun.defaultFrom,to:NumberRun.defaultTo,digits:nil,separator:NumberRun.defaultSeparator,rate:NumberRun.defaultRate)
        checkStream(defaults)
        precondition(defaults.count == 10000 && defaults.rate == 8 && defaults.wholeText().utf16.count == 40000)
        let full = try NumberRun(from:"0",to:"99999",digits:nil,separator:.space,rate:100)
        checkStream(full)
        precondition(full.duration == "16m 40s")
        print("All 1200 pacing cases, default and maximum speed tests passed")
        try checkSlowdown()

        let writer = KeyboardWriter()
        for unit in "0123456789 ,\n".utf16 {
            guard let pair = writer.events(unit) else {
                print("Tests need access to macOS window services.")
                exit(2)
            }
            precondition(pair.count == 2 && pair[0].type == .keyDown && pair[1].type == .keyUp)
            for event in pair {
                let key = Int(event.getIntegerValueField(.keyboardEventKeycode))
                precondition(key != kVK_Return && key != kVK_Tab && key != kVK_ANSI_V && event.flags.isEmpty)
            }
        }
        print("Character pair tests passed.")
    }
}
