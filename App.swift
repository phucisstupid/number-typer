import Cocoa
import ApplicationServices

private func add<T:NSView>(_ view: T, to parent: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> T {
    view.frame = NSRect(x: x, y: parent.bounds.height - y - h, width: w, height: h)
    parent.addSubview(view)
    return view
}

@discardableResult
private func label(_ parent: NSView, _ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                   _ size: CGFloat = 13, _ weight: NSFont.Weight = .regular, _ color: NSColor = .labelColor) -> NSTextField {
    let v = NSTextField(labelWithString: text)
    v.font = .systemFont(ofSize: size, weight: weight)
    v.textColor = color
    v.lineBreakMode = .byTruncatingTail
    return add(v,to:parent,x,y,w,h)
}

private final class Surface: NSView {
    var tint = NSColor.controlAccentColor
    var fill = CGFloat(0.08)
    var radius = CGFloat(13)
    override func draw(_ dirtyRect: NSRect) {
        let p = NSBezierPath(roundedRect: bounds.insetBy(dx:0.5,dy:0.5), xRadius:radius, yRadius:radius)
        tint.withAlphaComponent(fill).setFill()
        p.fill()
        tint.withAlphaComponent(0.18).setStroke()
        p.stroke()
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    private var window: NSWindow!
    private var panel: NSPanel!
    private let from = NSTextField(string:NumberRun.defaultFrom)
    private let to = NSTextField(string:NumberRun.defaultTo)
    private let digits = NSPopUpButton()
    private let separator = NSPopUpButton()
    private let speed = NSSlider(value: Double(NumberRun.defaultRate), minValue: 1, maxValue: 100, target: nil, action: nil)
    private let liveSpeed = NSSlider()
    private var liveRate: NSTextField!
    private var rate: NSTextField!
    private var speedTitle: NSTextField!
    private var mode: NSSegmentedControl!
    private var lastMode = 0
    private var modeRates = Array(repeating: Double(NumberRun.defaultRate), count: 2)
    private var onPhone: Bool { mode.selectedSegment == 1 }
    private var lastPermission: Bool?
    private var samples: NSTextField!
    private var summary: NSTextField!
    private var hint: NSTextField!
    private var progress: NSProgressIndicator!
    private var stage: NSTextField!
    private var details: NSTextField!
    private let access = NSButton()
    private let start = NSButton()
    private let copyAll = NSButton()
    private var plan: NumberRun?
    private var session: TypingSession?
    private var copying = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        menus()
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:532,height:555),
                          styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],
                          backing:.buffered,defer:false)
        window.delegate = self
        window.title = "Number Typer"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        let root = window.contentView!
        let icon = NSImageView(image:logo(50))
        _ = add(icon,to:root,24,41,50,50)
        label(root,"Number Typer",84,50,241,32,24,.bold)
        access.bezelStyle = .accessoryBarAction
        access.isBordered = false
        access.font = .systemFont(ofSize:12, weight:.medium)
        access.imagePosition = .imageLeading
        access.target = self
        access.action = #selector(openAccess)
        access.toolTip = "Open Accessibility in System Settings"
        _ = add(access,to:root,327,50,181,32)
        refreshAccess()
        mode = NSSegmentedControl(labels:["Mac & Web", "iPhone Mirroring"],trackingMode:.selectOne,target:self,action:#selector(update))
        mode.controlSize = .large
        mode.segmentDistribution = .fillEqually
        mode.selectedSegment = 0
        mode.setAccessibilityLabel("Destination")
        _ = add(mode,to:root,24,103,484,39)
        for (x,title,field) in [(CGFloat(28),"From",from),(CGFloat(198),"To",to)] {
            label(root,title,x,160,140,20,13,.medium)
            field.font = .monospacedDigitSystemFont(ofSize:17,weight:.regular)
            field.controlSize = .large
            field.bezelStyle = .roundedBezel
            field.delegate = self
            field.setAccessibilityLabel(title)
            field.cell?.isScrollable = true
            _ = add(field,to:root,x-2,184,154,34)
        }
        label(root,"Minimum digits",368,160,140,20,13,.medium)
        digits.addItems(withTitles: ["Automatic"] + (1...12).map(String.init))
        digits.toolTip = "Automatic uses the wider of the two entries. Extra digits are never cut off."
        digits.setAccessibilityLabel("Minimum digits")
        digits.controlSize = .large
        _ = add(digits,to:root,364,181,144,40)
        let line = NSBox()
        line.boxType = .separator
        _ = add(line,to:root,28,237,476,1)
        label(root,"Between numbers",28,257,184,20,13,.medium)
        separator.addItems(withTitles: Separator.allCases.map(\.title))
        separator.selectItem(at: NumberRun.defaultSeparator.rawValue)
        separator.controlSize = .large
        separator.setAccessibilityLabel("Between numbers")
        _ = add(separator,to:root,24,278,192,40)
        speedTitle = label(root,"Speed",246,257,73,20,13,.medium)
        rate = label(root,"",318,257,186,20,13,.regular,.secondaryLabelColor)
        rate.alignment = .right
        speed.isContinuous = true
        speed.setAccessibilityLabel("Numbers per second")
        _ = add(speed,to:root,244,285,262,24)
        for control: NSControl in [digits, separator, speed] {
            control.target = self
            control.action = #selector(update)
        }
        let preview = add(Surface(),to:root,28,335,476,105)
        preview.tint = .systemBlue
        label(preview,"Preview",16,14,85,20,13,.semibold)
        summary = label(preview,"",96,14,335,20,12,.regular,.secondaryLabelColor)
        summary.alignment = .right
        samples = label(preview,"",16,49,444,32,20,.medium)
        hint = label(root,"",28,457,476,36,12,.regular,.secondaryLabelColor)
        hint.maximumNumberOfLines = 2
        hint.lineBreakMode = .byWordWrapping
        configureButton(copyAll, "Copy All", "doc.on.doc", #selector(copyList))
        configureButton(start, "Start Typing", "play.fill", #selector(begin))
        _ = add(copyAll,to:root,22,490,143,43)
        _ = add(start,to:root,295,490,215,43)
        start.keyEquivalent = "\r"
        buildPanel()
        update()
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
        NSApp.activate(ignoringOtherApps:true)
        #if PREVIEW
        DispatchQueue.main.asyncAfter(deadline:.now()+0.45) {
            let bitmap = root.bitmapImageRepForCachingDisplay(in:root.bounds)!
            root.cacheDisplay(in:root.bounds,to:bitmap)
            try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
            NSApp.terminate(nil)
        }
        #endif
    }

    private func menus() {
        let bar = NSMenu()
        let appMenu = NSMenu()
        bar.addItem(withTitle:"Number Typer",action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(withTitle:"About Number Typer",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle:"Hide Number Typer",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        appMenu.addItem(withTitle:"Quit Number Typer",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = NSMenu(title:"Edit")
        bar.addItem(withTitle:"Edit",action:nil,keyEquivalent:"").submenu = edit
        for (name,sel,key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(sel),keyEquivalent:key)
        }
        NSApp.mainMenu = bar
    }

    private func configureButton(_ button:NSButton, _ title:String, _ symbol:String, _ action:Selector) {
        button.title = title
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil)
        button.imagePosition = .imageLeading
        button.target = self
        button.action = action
    }

    private func buildPanel() {
        panel = NSPanel(contentRect:NSRect(x:0,y:0,width:366,height:132),styleMask:[.nonactivatingPanel,.titled,.fullSizeContentView],backing:.buffered,defer:false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        let root = panel.contentView!
        stage = label(root,"",20,16,220,23,15,.semibold)
        details = label(root,"",20,42,237,20,12,.regular,.secondaryLabelColor)
        let stop = NSButton()
        configureButton(stop,"Stop","stop.fill",#selector(cancel))
        stop.contentTintColor = .systemRed
        _ = add(stop,to:root,253,18,98,42)
        progress = add(NSProgressIndicator(),to:root,20,69,326,10)
        progress.style = .bar
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = 1
        liveRate = label(root,"",20,93,123,20,13,.medium)
        liveSpeed.minValue = speed.minValue
        liveSpeed.maxValue = speed.maxValue
        liveSpeed.isContinuous = true
        liveSpeed.target = self
        liveSpeed.action = #selector(changeLiveSpeed)
        liveSpeed.setAccessibilityLabel("Numbers per second")
        _ = add(liveSpeed,to:root,144,89,204,24)
    }

    func applicationDidBecomeActive(_ notification: Notification) { refreshAccess() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { session == nil }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let session { session.cancel() }
        else { window.makeKeyAndOrderFront(nil) }
        return true
    }

    private func refreshAccess() {
        let trusted = AXIsProcessTrusted()
        access.title = trusted ? " Accessibility on" : " Enable Accessibility"
        access.image = NSImage(systemSymbolName:trusted ? "checkmark.circle.fill" : "lock.open", accessibilityDescription:nil)
        access.contentTintColor = trusted ? .systemGreen : .systemBlue
        if lastPermission != trusted {
            lastPermission = trusted
            if mode != nil && session == nil && !copying { update() }
        }
    }

    @objc private func openAccess() {
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            hint.stringValue = "Enable Number Typer in Accessibility, then return here. Reopen the app if needed."
        }
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func controlTextDidChange(_ obj: Notification) { update() }

    @objc private func update() {
        if lastMode != mode.selectedSegment {
            modeRates[lastMode] = speed.doubleValue
            lastMode = mode.selectedSegment
            speed.doubleValue = modeRates[lastMode]
        }
        speed.toolTip = "Each number’s digits and separator are spaced evenly. Lower the speed if the editor misses characters."
        let perSecond = Int(speed.doubleValue.rounded())
        copyAll.isHidden = onPhone
        separator.item(at: Separator.newline.rawValue)?.isHidden = onPhone
        if onPhone && separator.indexOfSelectedItem == Separator.newline.rawValue { separator.selectItem(at: NumberRun.defaultSeparator.rawValue) }
        start.title = "Start Typing"
        rate.stringValue = "\(perSecond) \(perSecond == 1 ? "number" : "numbers") / sec"
        do {
            let run = try NumberRun(from:from.stringValue, to:to.stringValue,
                                    digits:digits.indexOfSelectedItem == 0 ? nil : digits.indexOfSelectedItem,
                                    separator:Separator(rawValue:separator.indexOfSelectedItem) ?? NumberRun.defaultSeparator,
                                    rate:perSecond)
            plan = run
            samples.stringValue = run.preview
            samples.textColor = .labelColor
            let size = min(21.0, 710.0 / CGFloat(run.preview.count))
            samples.font = .monospacedSystemFont(ofSize:size,weight:.medium)
            summary.stringValue = "\(run.count.formatted()) \(run.count == 1 ? "number" : "numbers")  ·  ~\(run.duration)"
            hint.stringValue = onPhone
                ? "After Start, click in a mirrored note within 5 seconds. Esc stops typing. If digits are missing, lower the speed."
                : "After Start, click in an editable field in Helium or a Mac app within 5 seconds. Press Esc to stop."
        } catch {
            plan = nil
            samples.font = .systemFont(ofSize:14,weight:.medium)
            samples.textColor = .systemRed
            samples.stringValue = (error as? NumberRun.Problem)?.rawValue ?? "Check the range."
            summary.stringValue = ""
            hint.stringValue = ""
        }
        start.isEnabled = plan != nil && !copying
        copyAll.isEnabled = start.isEnabled
    }

    @objc private func copyList() {
        guard let run = plan, !copying else { return }
        copying = true
        mode.isEnabled = false
        start.isEnabled = false
        copyAll.isEnabled = false
        hint.stringValue = "Preparing \(run.count.formatted()) numbers…"
        DispatchQueue.global(qos:.userInitiated).async { [self] in
            let text = run.wholeText()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.copying = false
                self.mode.isEnabled = true
                self.update()
                NSPasteboard.general.clearContents()
                let copied = NSPasteboard.general.setString(text, forType:.string)
                self.hint.stringValue = copied ? "Copied the list." : "Couldn’t copy the list."
            }
        }
    }

    @objc private func begin() {
        update()
        guard let run = plan, session == nil, !copying else { return }
        guard AXIsProcessTrusted() else { openAccess(); return }
        if onPhone && !Mirror.running {
            hint.stringValue = "Open iPhone Mirroring and select a note before starting."
            return
        }
        showSession(TypingSession(run, phone: onPhone))
    }

    @objc private func changeLiveSpeed() {
        guard let session else { return }
        let value = liveSpeed.doubleValue.rounded()
        guard speed.doubleValue != value else { return }
        speed.doubleValue = value
        update()
        liveRate.stringValue = rate.stringValue
        session.changeRate(to: Int(value))
    }

    private func showSession(_ typing: TypingSession) {
        session = typing
        liveSpeed.doubleValue = Double(typing.run.rate)
        liveRate.stringValue = rate.stringValue
        typing.onStatus = { [weak self] title, message, percent in
            self?.stage.stringValue = title
            self?.details.stringValue = message
            self?.progress.doubleValue = percent
        }
        typing.onFinish = { [weak self] message in
            guard let self else { return }
            self.session = nil
            self.panel.orderOut(nil)
            self.hint.stringValue = message
            self.window.orderFront(nil)
            if NSApp.isActive { self.window.makeKey() }
        }
        let visible = (window.screen ?? NSScreen.main)!.visibleFrame
        panel.setFrameTopLeftPoint(NSPoint(x:visible.midX-panel.frame.width/2,y:visible.maxY-12))
        panel.orderFrontRegardless()
        window.orderOut(nil)
        typing.start()
    }

    @objc private func cancel() { session?.cancel() }
}

@main
enum NumberTyper {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
