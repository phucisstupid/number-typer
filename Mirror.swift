import Cocoa

struct NoteTyping {
    let ticks: Int
    private(set) var phase = 0
    private var units = [UInt16]()

    init(_ run: NumberRun) { ticks = run.phoneTicks }

    mutating func advance(_ run: NumberRun, index: Int) -> ArraySlice<UInt16> {
        if phase == 0 { units = Array(run.chunk(index).utf16) }
        let begin = (phase * units.count + ticks - 1) / ticks
        phase += 1
        let end = (phase * units.count + ticks - 1) / ticks
        if phase == ticks { phase = 0 }
        return units[begin..<end]
    }
}

enum Mirror {
    static let identifier = "com.apple.ScreenContinuity"
    static var running: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier:identifier).contains { !$0.isTerminated }
    }
}
