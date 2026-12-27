import Cocoa

enum Mirror {
    static let identifier = "com.apple.ScreenContinuity"
    static var running: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier:identifier).contains { !$0.isTerminated }
    }
}
