import AppKit
import ApplicationServices
import SwiftUI

@MainActor
final class SelectionController: NSObject, ObservableObject {
    private let preferences = UserDefaults.standard
    @Published private(set) var enabled = UserDefaults.standard.bool(forKey: "floatingEnabled")
    @Published private(set) var foloOnly = !UserDefaults.standard.bool(forKey: "allApplications")
    @Published private(set) var trusted = AXIsProcessTrusted()
    var onTranslate: ((String) -> Void)?
    var onChange: (() -> Void)?

    private var monitor: Any?
    private var permissionCheck: Task<Void, Never>?
    private var pending: Task<Void, Never>?
    private var expiry: Task<Void, Never>?
    private var preparedPID: pid_t?
    private var gesture: (start: CGPoint, pid: pid_t)?
    private let bubble = TranslateBubble()

    var summary: String {
        if !enabled { return "划词翻译已关闭" }
        if !trusted { return "等待辅助功能授权" }
        return foloOnly ? "划词翻译 · 仅 Folo" : "划词翻译 · 所有支持的应用"
    }

    func start() {
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        reconcile()
    }

    func setEnabled(_ value: Bool) {
        preferences.set(value, forKey: "floatingEnabled")
        enabled = value
        reconcile()
        if value && !trusted { requestPermission() }
    }

    func requestPermission() {
        let key = "AXTrustedCheckOptionPrompt" // Swift 6 imports the C key as a mutable global.
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    func setFoloOnly(_ value: Bool) {
        preferences.set(!value, forKey: "allApplications")
        foloOnly = value
        dismiss()
        onChange?()
    }

    private func reconcile() {
        trusted = AXIsProcessTrusted()
        if enabled && trusted {
            if monitor == nil {
                monitor = NSEvent.addGlobalMonitorForEvents(
                    matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .otherMouseDown, .scrollWheel]
                ) { [weak self] event in
                    // AppKit delivers global monitor callbacks on the main thread.
                    MainActor.assumeIsolated { self?.handle(event) }
                }
            }
            prepareIfNeeded()
        } else {
            dismiss()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            preparedPID = nil
        }
        permissionCheck?.cancel()
        if enabled {
            permissionCheck = Task { [weak self] in
                while !Task.isCancelled {
                    let delay = self?.trusted == true ? 8 : 1
                    do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                    guard let self else { return }
                    if self.trusted != AXIsProcessTrusted() {
                        self.reconcile()
                        return
                    }
                }
            }
        }
        onChange?()
    }

    @objc private func appChanged(_ notification: Notification) {
        dismiss()
        prepareIfNeeded()
    }

    private func prepareIfNeeded() {
        guard enabled, trusted,
              let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier == SelectionPolicy.foloID,
              app.processIdentifier != preparedPID else { return }
        let pid = app.processIdentifier
        preparedPID = pid
        Task.detached { SelectionReader.prepareFolo(pid: pid) }
    }

    private func handle(_ event: NSEvent) {
        guard event.type == .leftMouseUp else {
            dismiss()
            if event.type == .leftMouseDown,
               let app = NSWorkspace.shared.frontmostApplication,
               SelectionPolicy.accepts(bundleID: app.bundleIdentifier, foloOnly: foloOnly) {
                prepareIfNeeded()
                gesture = (NSEvent.mouseLocation, app.processIdentifier)
            }
            return
        }
        let point = NSEvent.mouseLocation
        guard let gesture else { return }
        self.gesture = nil
        guard SelectionPolicy.isSelection(start: gesture.start, end: point, clicks: event.clickCount),
              let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }),
              let primary = NSScreen.screens.first else { return }

        // AX uses a top-left origin on the primary display, AppKit uses bottom-left.
        let hit = CGPoint(x: point.x, y: primary.frame.maxY - point.y)
        let pid = gesture.pid
        let frame = SelectionPolicy.buttonFrame(at: point, inside: screen.visibleFrame)
        pending = Task { [weak self] in
            for delay in [100, 180] {
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                guard !Task.isCancelled,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
                let text = await Task.detached { SelectionReader.read(pid: pid, at: hit) }.value
                guard let self, !Task.isCancelled,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
                guard let text else { continue }
                self.bubble.present(frame: frame) { [weak self] in
                    self?.dismiss()
                    self?.onTranslate?(text)
                }
                self.expiry = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(9)) } catch { return }
                    self?.dismiss()
                }
                return
            }
        }
    }

    func dismiss() {
        gesture = nil
        pending?.cancel()
        pending = nil
        expiry?.cancel()
        expiry = nil
        bubble.hide()
    }
}
