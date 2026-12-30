import AppKit
import SwiftUI

final class TranslateWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var outsideClickMonitor: Any?
    private var hasRequest = false
    private let selection = SelectionController()
    private var status: NSStatusItem?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        let main = NSMenu()
        for (title, entries) in [
            ("选词翻译", [("关闭窗口", #selector(NSWindow.performClose(_:)), "w"), ("退出", #selector(NSApplication.terminate(_:)), "q")]),
            ("编辑", [("复制", #selector(NSText.copy(_:)), "c"), ("全选", #selector(NSText.selectAll(_:)), "a")])
        ] {
            let item = main.addItem(withTitle: title, action: nil, keyEquivalent: "")
            let menu = NSMenu(title: title)
            item.submenu = menu
            for (name, selector, key) in entries {
                menu.addItem(withTitle: name, action: selector, keyEquivalent: key)
            }
        }
        NSApp.mainMenu = main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        selection.onTranslate = { [weak self] text in self?.translate(text) }
        selection.onChange = { [weak self] in self?.refreshMenu() }
        selection.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak self] in
            guard let self, !self.hasRequest else { return }
            self.settings()
        }
    }

    @objc private func settings() {
        stopMonitoringOutsideClicks()
        show(SettingsView(controller: selection) { [weak self] in
            self?.translate("Reading helps us discover new ideas.")
        }, height: 315)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { settings() } else { window?.makeKeyAndOrderFront(nil) }
        return true
    }

    private func refreshMenu() {
        if !selection.enabled {
            if let status { NSStatusBar.system.removeStatusItem(status) }
            status = nil
            return
        }
        let item = status ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status = item
        item.button?.image = NSImage(systemSymbolName: "translate", accessibilityDescription: "选词翻译")
        item.button?.toolTip = "选词翻译"
        let menu = NSMenu()
        menu.addItem(withTitle: selection.summary, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "划词翻译设置…", action: #selector(settings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "关闭划词翻译", action: #selector(disable), keyEquivalent: "").target = self
        menu.addItem(withTitle: "退出选词翻译", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
    }

    @objc private func disable() {
        selection.setEnabled(false)
        if window?.isVisible != true { NSApp.terminate(nil) }
    }

    @objc(translateSelection:userData:error:)
    func translateSelection(_ board: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let value = board.string(forType: .string) ?? board.string(forType: NSPasteboard.PasteboardType("NSStringPboardType")),
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error.pointee = "请先选中要翻译的文字。"
            return
        }
        translate(value)
    }

    func translate(_ value: String) {
        hasRequest = true
        let clean = value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2029}", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let result = ResultView(clean) { [weak self] in self?.settings() }
        show(result, height: clean.count < 45 ? 245 : (clean.count < 200 ? 315 : 405))
        // Global events go to other apps, so our own controls and menus stay interactive.
        if outsideClickMonitor == nil {
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
                matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let window = self.window, window.attachedSheet == nil else { return }
                    window.performClose(nil)
                }
            }
        }
    }

    private func stopMonitoringOutsideClicks() {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
    }

    func show<V: View>(_ view: V, height: CGFloat) {
        selection.dismiss()
        let rect = NSRect(x: 0, y: 0, width: 460, height: height)
        let w = window ?? TranslateWindow(contentRect: rect, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window = w
        w.title = "选词翻译"
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isMovableByWindowBackground = true
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.level = .floating
        w.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        w.standardWindowButton(.zoomButton)?.isHidden = true
        w.standardWindowButton(.miniaturizeButton)?.isHidden = true
        let hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = [.minSize]
        w.contentView = hosting
        w.setContentSize(rect.size)
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main {
            let bounds = screen.visibleFrame.insetBy(dx: 10, dy: 10)
            let x = min(max(bounds.minX, mouse.x - 110), bounds.maxX - w.frame.width)
            let y = mouse.y - 16 - w.frame.height
            w.setFrameOrigin(NSPoint(x: x, y: y >= bounds.minY ? y : min(bounds.maxY - w.frame.height, mouse.y + 16)))
        }
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        stopMonitoringOutsideClicks()
        window?.contentView = nil
        window = nil
        if !selection.enabled { NSApp.terminate(nil) }
    }

}

@main struct SelectionTranslate {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = Delegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
