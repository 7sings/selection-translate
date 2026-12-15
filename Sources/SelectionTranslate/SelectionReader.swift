import ApplicationServices
import Foundation

// All cross-process calls run off the main actor and use a short timeout.
enum SelectionReader {
    private static func value(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }

    private static func element(_ owner: AXUIElement, _ key: String) -> AXUIElement? {
        guard let raw = value(owner, key), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        return (raw as! AXUIElement)
    }

    private static func secure(_ element: AXUIElement) -> Bool {
        value(element, kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole
            || (value(element, "AXProtectedContent") as? Bool == true)
    }

    private static func selection(in node: AXUIElement) -> String? {
        if let text = SelectionPolicy.usable(value(node, kAXSelectedTextAttribute) as? String) {
            return text
        }
        // Web content may offer only a range. Fetch the selected range, never the whole document.
        let pairs = [(kAXSelectedTextRangeAttribute, kAXStringForRangeParameterizedAttribute),
                     ("AXSelectedTextMarkerRange", "AXStringForTextMarkerRange")]
        for (rangeKey, stringKey) in pairs {
            guard let range = value(node, rangeKey) else { continue }
            var raw: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(node, stringKey as CFString, range, &raw) == .success,
               let text = SelectionPolicy.usable(raw as? String) { return text }
        }
        return nil
    }

    static func prepareFolo(pid: pid_t) {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        // Electron may lazily create its web accessibility tree.
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    static func read(pid: pid_t, at point: CGPoint) -> String? {
        guard AXIsProcessTrusted() else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.18)
        let focused = element(app, kAXFocusedUIElementAttribute)
        if let focused, secure(focused) { return nil }

        // Static text in a web view often exposes the selection through its web area.
        var hit: AXUIElement?
        AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &hit)
        for _ in 0..<8 {
            guard let node = hit else { break }
            var owner: pid_t = 0
            guard AXUIElementGetPid(node, &owner) == .success, owner == pid,
                  !secure(node) else { return nil }
            if let text = selection(in: node) {
                return text
            }
            if value(node, kAXRoleAttribute) as? String == kAXWindowRole { break }
            hit = element(node, kAXParentAttribute)
        }
        guard let focused else { return nil }
        return selection(in: focused)
    }
}
