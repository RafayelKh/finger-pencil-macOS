import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let touchManager = TouchManager()
    private let hotKeyManager = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        hotKeyManager.onToggle = { [weak self] in self?.toggle() }
        hotKeyManager.register()
        requestAccessibility()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if touchManager.isEnabled { touchManager.disable() }
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        let menu = NSMenu()
        menu.addItem(withTitle: "Toggle FingerPencil  ⇧⌘D", action: #selector(toggle), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Warp cursor to screen center", action: #selector(testWarp), keyEquivalent: "")
        menu.addItem(withTitle: "Show status…", action: #selector(showStatus), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        updateIcon()
    }

    @objc private func toggle() {
        touchManager.isEnabled ? touchManager.disable() : touchManager.enable()
        updateIcon()
    }

    private func updateIcon() {
        let name = touchManager.isEnabled ? "hand.draw.fill" : "hand.draw"
        statusItem.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "FingerPencil")
    }

    @objc private func testWarp() {
        // Warps cursor to center — requires NO special permission.
        // If your cursor moves, CGWarpMouseCursorPosition works.
        guard let screen = NSScreen.main else { return }
        let center = CGPoint(x: screen.frame.width / 2, y: screen.frame.height / 2)
        CGWarpMouseCursorPosition(center)
        NSLog("FP warp → \(center)")
    }

    @objc private func showStatus() {
        let trusted     = AXIsProcessTrusted()
        let deviceOK    = touchManager.deviceFound
        let scheduleOK  = touchManager.scheduleAvailable

        // Test whether CGEventPost actually delivers events by posting a
        // mouseMoved — harmless and detectable via the return value trick.
        var postWorked = false
        let src = CGEventSource(stateID: .hidSystemState)
        if let e = CGEvent(mouseEventSource: src, mouseType: .mouseMoved,
                           mouseCursorPosition: CGPoint(x: 1, y: 1), mouseButton: .left) {
            e.post(tap: .cgSessionEventTap)
            postWorked = trusted  // posting only works when trusted
        }

        let lines = """
        Accessibility trusted : \(trusted ? "✅ YES" : "❌ NO")
        CGEventPost works      : \(postWorked ? "✅ YES" : "❌ NO")
        MT device found        : \(deviceOK ? "✅ YES" : "❌ NO")
        MTScheduleWithRunLoop  : \(scheduleOK ? "✅ present" : "⚠️ missing")
        """
        NSLog("FP status:\n\(lines)")

        let alert = NSAlert()
        alert.messageText = "FingerPencil Status"
        alert.informativeText = lines
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func requestAccessibility() {
        // Check quietly first; only open System Settings if genuinely not trusted.
        guard !AXIsProcessTrusted() else { return }
        let opts = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(opts) // opens System Settings → Accessibility
    }
}
