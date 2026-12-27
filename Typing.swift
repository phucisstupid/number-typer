import Cocoa
import ApplicationServices
import Carbon.HIToolbox

// Chromium can delay exposing the web accessibility tree for two seconds.
// Request it during the countdown and release our request at the end.
final class BrowserAccess {
    static let helium = "net.imput.helium"
    private var requested: AXUIElement?
    private var pid: pid_t?
    func prepare(_ app: NSRunningApplication?) {
        guard let app, app.bundleIdentifier == Self.helium, app.processIdentifier != pid else { return }
        release()
        pid = app.processIdentifier
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.2)
        _ = Destination.attribute(ax, kAXRoleAttribute)
        let key = "AXEnhancedUserInterface" as CFString
        if Destination.attribute(ax, key as String) as? Bool != true,
           AXUIElementSetAttributeValue(ax,key,kCFBooleanTrue) == .success { requested = ax }
    }
    func release() {
        if let requested {
            AXUIElementSetAttributeValue(requested, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse)
        }
        requested = nil
        pid = nil
    }
    deinit { release() }
}


// Only inspect the kind and identity of the focused control. Never read its contents.
struct Destination {
    let pid: pid_t
    let name: String
    let application: AXUIElement
    let field: AXUIElement
    let phone: Bool

    static func attribute(_ item: AXUIElement, _ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, name as CFString, &result) == .success else { return nil }
        return result
    }

    static func focus(_ application: AXUIElement) -> AXUIElement? {
        guard let element = attribute(application, kAXFocusedUIElementAttribute),
              CFGetTypeID(element) == AXUIElementGetTypeID() else { return nil }
        return (element as! AXUIElement)
    }

    static func suitable(_ element: AXUIElement) -> Bool {
        guard let role = attribute(element, kAXRoleAttribute) as? String else { return false }
        let subrole = attribute(element, kAXSubroleAttribute) as? String
        guard subrole != kAXSecureTextFieldSubrole else { return false }
        if attribute(element, kAXEnabledAttribute) as? Bool == false { return false }
        if attribute(element, "AXReadOnly") as? Bool == true { return false }
        if [kAXTextAreaRole,kAXTextFieldRole,kAXComboBoxRole,"AXTextView","AXSearchField"].contains(role) { return true }
        if ["AXWebArea", "AXGroup", "AXStaticText"].contains(role),
           attribute(element, "AXEditable") as? Bool == true { return true }
        var canEdit = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &canEdit) == .success && canEdit.boolValue
    }

    init?(phone: Bool) {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != getpid(), front.activationPolicy == .regular else { return nil }
        self.phone = phone
        guard (front.bundleIdentifier == Mirror.identifier) == phone else { return nil }
        pid = front.processIdentifier
        name = front.localizedName ?? "Editor"
        application = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(application, 0.25)
        guard let element = Self.focus(application) else { return nil }
        if phone {
            guard Self.attribute(element, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole,
                  let role = Self.attribute(element,kAXRoleAttribute) as? String,
                  !["AXButton","AXSheet","AXDialog","AXMenu","AXToolbar"].contains(role) else { return nil }
        } else if !Self.suitable(element) { return nil }
        field = element
    }

    func isCurrent() -> Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              let focused = Self.focus(application), CFEqual(focused,field) else { return false }
        if phone {
            return Self.attribute(focused, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole
        }
        return true
    }
}

// Post printable text only. A line break is Unicode text, never a Return key press.
final class KeyboardWriter {
    private let source = CGEventSource(stateID: .privateState)

    // Give each printable character its own matching virtual key and Unicode
    // value. Web editors often consume only one character from a key event.
    func events(_ unit: UInt16) -> [CGEvent]? {
        let code: Int
        switch unit {
        case 48...57:
            code = [kVK_ANSI_0,kVK_ANSI_1,kVK_ANSI_2,kVK_ANSI_3,kVK_ANSI_4,
                    kVK_ANSI_5,kVK_ANSI_6,kVK_ANSI_7,kVK_ANSI_8,kVK_ANSI_9][Int(unit-48)]
        case 32: code = kVK_Space
        case 44: code = kVK_ANSI_Comma
        case 10: code = kVK_Space // Unicode line feed, never Return
        default: return nil
        }
        guard let source,
              let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(code), keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(code), keyDown: false) else { return nil }
        for event in [down,up] {
            event.flags = []
            event.keyboardSetUnicodeString(stringLength: 1, unicodeString: [unit])
        }
        return [down,up]
    }

    func send(_ unit: UInt16, to pid: pid_t) -> Bool {
        guard let pair = events(unit) else { return false }
        for event in pair { event.postToPid(pid) }
        return true
    }
}

// Anchor the next key to the last actual send. A late timer must never
// trigger a burst of overdue keys, even when the slider is being dragged.
final class KeyTimer {
    private(set) var rate: Int
    private var lastSend: DispatchTime?
    private var fraction = 0.0
    private let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
    var onReady: (() -> Void)?

    init(rate: Int) {
        self.rate = rate
        timer.setEventHandler { [weak self] in self?.fireIfDue() }
        timer.activate()
    }

    deinit { timer.cancel() }

    func changeRate(to value: Int) {
        guard value != rate, value > 0 else { return }
        rate = value
        if let lastSend { timer.schedule(deadline: lastSend + fraction / Double(rate)) }
    }

    func wait(_ fraction: Double) {
        let now = DispatchTime.now()
        lastSend = now
        self.fraction = fraction
        timer.schedule(deadline: now + fraction / Double(rate))
    }

    private func fireIfDue() {
        guard let lastSend else { return }
        let deadline = lastSend + fraction / Double(rate)
        guard DispatchTime.now() >= deadline else {
            timer.schedule(deadline: deadline)
            return
        }
        self.lastSend = nil
        onReady?()
    }

    func cancel() {
        lastSend = nil
        timer.cancel()
    }
}

final class TypingSession {
    let run: NumberRun
    var onStatus: ((String,String,Double) -> Void)?
    var onFinish: ((String) -> Void)?
    private var countdown: Timer?
    private let keyTimer: KeyTimer
    private var stream: KeystrokeStream
    private var monitor: Any?
    private var local: Any?
    private var destination: Destination?
    private let writer = KeyboardWriter()
    private let web = BrowserAccess()
    private var waitingForBrowser: pid_t?
    private var sent: Int { stream.completed }
    private var deadline = 0.0
    private var nextUpdate = 0.0

    private let phone: Bool
    private var clicked = false
    private var sampleStart = 0.0
    private var sampleCount = 0
    private var measuredRate: Int?
    init(_ run: NumberRun, phone: Bool = false) {
        self.run = run
        self.phone = phone
        stream = KeystrokeStream(run)
        keyTimer = KeyTimer(rate: run.rate)
        keyTimer.onReady = { [weak self] in self?.sendNextKey() }
    }

    func changeRate(to rate: Int) {
        guard keyTimer.rate != rate else { return }
        keyTimer.changeRate(to: rate)
        sampleStart = ProcessInfo.processInfo.systemUptime
        sampleCount = sent
        measuredRate = nil
    }

    func start() {
        deadline = ProcessInfo.processInfo.systemUptime + 5
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .leftMouseDown,.rightMouseDown]) { [weak self] event in
            guard let self else { return }
            if event.type == .keyDown {
                if event.keyCode == 53 { self.cancel() }
            } else if self.destination != nil { self.cancel() }
            else if event.type == .leftMouseDown && self.phone {
                self.clicked = true
            }
        }
        local = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { self?.cancel(); return nil }
            return event
        }
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
        countdown = timer
        RunLoop.main.add(timer, forMode: .common)
        tick()
    }

    func cancel() {
        if stream.isPartial {
            finish("Stopped mid-number. Check the last few characters before restarting.")
            return
        }
        finish(sent == 0 ? "Cancelled before typing." : "Stopped after sending \(sent.formatted()) numbers.")
    }

    private func finish(_ message: String) {
        countdown?.invalidate()
        countdown = nil
        keyTimer.cancel()
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        if let local { NSEvent.removeMonitor(local); self.local = nil }
        web.release()
        let callback = onFinish
        onFinish = nil
        callback?(message)
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        if CGEventSource.keyState(.combinedSessionState, key: 53) { cancel(); return }
        if destination == nil {
            let front = NSWorkspace.shared.frontmostApplication
            if !phone { web.prepare(front) }
            if now < deadline {
                let seconds = Int(ceil(deadline-now))
                let title = phone ? "Click inside your note" : "Click in a text field"
                let action = "Typing"
                onStatus?(title, "\(action) in \(seconds)s  ·  Esc to cancel", (now - deadline + 5) / 5)
                return
            }
            if phone && (!clicked || front?.bundleIdentifier != Mirror.identifier) {
                finish("Click inside your note in iPhone Mirroring during the countdown.")
                return
            }
            if !phone && front?.bundleIdentifier == Mirror.identifier {
                finish("Select iPhone Mirroring in Number Typer to type in a note.")
                return
            }
            guard AXIsProcessTrusted() else { finish("Enable Accessibility for Number Typer and try again."); return }
            if let pid = waitingForBrowser, pid != front?.processIdentifier {
                finish("The browser lost focus. Typing cancelled.")
                return
            }
            guard let target = Destination(phone: phone) else {
                if phone {
                    finish("No stable focus in iPhone Mirroring. Open a note, then click in its body during the countdown.")
                    return
                }
                if let front, front.bundleIdentifier == BrowserAccess.helium {
                    if now < deadline + 2.5 {
                        waitingForBrowser = front.processIdentifier
                        onStatus?("Checking Helium", "Click inside the editor", 1)
                        return
                    }
                    finish("Helium didn’t report an editable field. Click inside a text box or document and try again.")
                } else {
                    finish("Select an editable text field in another app during the countdown.")
                }
                return
            }
            destination = target
            countdown?.invalidate()
            countdown = nil
            sampleStart = ProcessInfo.processInfo.systemUptime
            sendNextKey()
        }
    }

    private func sendNextKey() {
        if CGEventSource.keyState(.combinedSessionState, key: 53) { cancel(); return }
        guard let target = destination, target.isCurrent() else {
            finish("Focus changed. Sent \(sent.formatted()) of \(run.count.formatted()).")
            return
        }
        let flags = CGEventSource.flagsState(.combinedSessionState)
        guard flags.intersection([.maskCommand,.maskControl,.maskAlternate,.maskShift]).isEmpty else {
            finish("Modifier key held. Sent \(sent.formatted()) of \(run.count.formatted()).")
            return
        }
        guard let unit = stream.current, writer.send(unit, to: target.pid) else {
            finish("Unable to send text.")
            return
        }
        let fraction = stream.advance()
        if sent == run.count {
            finish("Sent \(sent.formatted()) \(sent == 1 ? "number" : "numbers") to \(target.name).")
            return
        }
        keyTimer.wait(fraction)
        let now = ProcessInfo.processInfo.systemUptime
        if now >= nextUpdate {
            nextUpdate = now + 0.1
            let elapsed = now - sampleStart
            if phone && elapsed >= 1 {
                measuredRate = Int((Double(sent - sampleCount) / elapsed).rounded())
                sampleStart = now
                sampleCount = sent
            }
            let title = measuredRate.map { "iPhone · \($0) sent/sec" } ?? "Typing in \(target.name)"
            onStatus?(title, "\(sent.formatted()) of \(run.count.formatted())  ·  Esc to stop", stream.progress)
        }
    }
}
