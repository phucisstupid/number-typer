import Cocoa
import WebKit

// Run only in a private window, with no network requests or system keystrokes.
final class BrowserTest:NSObject, WKNavigationDelegate {
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:475,height:210), styleMask:[.titled],backing:.buffered,defer:false)
    let page = WKWebView(frame:NSRect(x:0,y:0,width:475,height:210))
    var result = 1
    let writer = KeyboardWriter()
    let sample = "00008 00009 00010, 0123456789"
    func start() {
        window.title = "Number Typer • local web typing test"
        window.contentView = page
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        page.navigationDelegate = self
        page.loadHTMLString("""
        <!doctype html><style>body{font:16px system-ui;margin:18px}input,textarea,div{display:block;font:17px monospace;width:420px;padding:6px;margin:6px 0;border:1px solid gray;min-height:24px}</style>
        Local keyboard test<input id="one"><textarea id="two"></textarea><div id="three" contenteditable></div>
        <script>let downs=0,ups=0,pastes=0;document.onkeydown=()=>downs++;document.onkeyup=()=>ups++;document.onpaste=()=>pastes++;</script>
        """,baseURL:nil)
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!) {
        window.makeFirstResponder(page)
        check(0)
    }
    func check(_ i: Int) {
        if i == 3 { exit(0) }
        let id = ["one","two","three"][i]
        page.evaluateJavaScript("downs=ups=pastes=0;document.getElementById('\(id)').focus();document.activeElement.id") { focused,_ in
            guard focused as? String == id else { print("Missing focus",id);exit(1) }
            DispatchQueue.main.asyncAfter(deadline:.now()+0.15) {
                for unit in self.sample.utf16 {
                    for event in self.writer.events(unit)! {
                        let key = NSEvent(cgEvent:event)!
                        if key.type == .keyDown { self.page.keyDown(with:key) } else { self.page.keyUp(with:key) }
                    }
                }
                DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {
                    self.page.evaluateJavaScript("[document.activeElement.value ?? document.activeElement.innerText,downs,ups,pastes]") { value,error in
                        guard let a = value as? [Any] else { print("Readback failed",String(describing:error)); exit(1) }
                        print(id,a)
                        guard a[0] as? String == self.sample,a[1] as? Int == self.sample.count,
                              a[2] as? Int == self.sample.count,a[3] as? Int == 0 else { exit(1) }
                        self.check(i+1)
                    }
                }
            }
        }
    }
}
@main enum WebTest {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let t = BrowserTest()
        t.start()
        DispatchQueue.main.asyncAfter(deadline:.now()+10) { print("Test timed out"); exit(1) }
        app.run()
        exit(Int32(t.result))
    }
}
