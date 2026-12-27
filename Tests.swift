import Foundation

@main enum Tests {
    static func main() throws {
        func make(_ from: String, _ to: String, digits: Int? = nil, separator: Separator = .space) throws -> NumberRun {
            try NumberRun(from:from,to:to,digits:digits,separator:separator,rate:NumberRun.defaultRate)
        }
        let full = try make(NumberRun.defaultFrom,NumberRun.defaultTo,separator:NumberRun.defaultSeparator)
        precondition(full.rate == 8 && full.duration == "20m 50s")
        precondition(full.value(0) == "0000" && full.value(full.count - 1) == "9999")
        let text = full.wholeText()
        precondition(full.count == 10000 && text.utf8.count == 40000)
        precondition(full.separator == .none && text.hasPrefix("000000010002"))
        precondition(text == (0..<10000).map { String(format:"%04d",$0) }.joined())
        print(full.preview, full.duration, "verified every value")
        let cases: [(NumberRun,String)] = [
            (try make("0","00002"), "00000 00001 00002"),
            (try make("0","0"), "0"),
            (try make("0","1",digits:5), "00000 00001"),
            (try make("09","11",separator:.newline), "09\n10\n11"),
            (try make("98","100",digits:2,separator:.comma), "98, 99, 100"),
            (try make("001","3",separator:.none), "001002003"),
            (try make("999999999998","999999999999"), "999999999998 999999999999")]
        for (run,s) in cases { precondition(run.wholeText() == s) }
        for (from,to) in [("2","1"),("-1","5"),("abc","3"),("","10"),("1","1000001"),("1","1000000000000")] {
            precondition((try? make(from,to)) == nil)
        }
        print("All range, separator and validation cases passed.")
    }
}
