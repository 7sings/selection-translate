import AppKit
import SwiftUI

@MainActor
final class TranslateBubble {
    private let panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        return panel
    }()

    func present(frame: CGRect, action: @escaping () -> Void) {
        let content = NSHostingView(rootView: BubbleButton(action: action))
        content.sizingOptions = []
        panel.contentView = content
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        guard panel.contentView != nil else { return }
        panel.orderOut(nil)
        panel.contentView = nil
    }
}

private struct BubbleButton: View {
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            Label("翻译", systemImage: "translate")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(hovering ? Color(red: 0.02, green: 0.48, blue: 0.48)
                                     : Color(red: 0.02, green: 0.35, blue: 0.38), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.25)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .allowsWindowActivationEvents(true)
        .onHover { hovering = $0 }
        .accessibilityLabel("翻译成简体中文")
    }
}
