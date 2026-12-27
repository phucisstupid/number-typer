import Cocoa
import Carbon.HIToolbox
@main enum KeyboardTests {
    static func main() throws {
        for rate in 1...100 {
            for sep in [Separator.space, .comma, .none] {
                for width in [1, 5, 12] {
                    let run = try NumberRun(from:"0", to:"105", digits:width, separator:sep, rate:rate)
                    var note = NoteTyping(run)
                    var received = [UInt16]()
                    for i in 0..<run.count {
                        for _ in 0..<note.ticks { received += note.advance(run, index:i) }
                        precondition(note.phase == 0)
                    }
                    precondition(String(decoding:received,as:UTF16.self) == run.wholeText())
                    precondition(abs(run.interval(phone:true) * Double(note.ticks * rate) - 1) < 0.00001)
                    precondition(run.interval(phone:false) == 1.0 / Double(rate))
                }
            }
        }
        let defaults = try NumberRun(from:NumberRun.defaultFrom,to:NumberRun.defaultTo,digits:nil,separator:NumberRun.defaultSeparator,rate:NumberRun.defaultRate)
        var stream = NoteTyping(defaults)
        var units = [UInt16]()
        for i in 0..<defaults.count {
            for _ in 0..<stream.ticks { units += stream.advance(defaults,index:i) }
        }
        precondition(String(decoding:units,as:UTF16.self) == defaults.wholeText())
        precondition(defaults.count == 10000 && defaults.rate == 20 && units.count == 40000)
        print("iPhone default stream verified")
        let full = try NumberRun(from:"0",to:"99999",digits:nil,separator:.space,rate:100)
        var phone = NoteTyping(full)
        var all = [UInt16]()
        for index in 0..<full.count { all += phone.advance(full,index:index) }
        precondition(String(decoding:all,as:UTF16.self) == full.wholeText() && full.duration == "16m 40s")
        print("All 900 pacing cases and full-range maximum speed test passed")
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
        precondition(writer.events(13) == nil && writer.events(9) == nil)
        print("Character pair tests passed.")
    }
}
