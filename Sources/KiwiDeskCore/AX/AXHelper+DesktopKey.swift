import ApplicationServices
import Foundation

extension AXHelper {
    /// Who holds the key of the desktop's app (#3848). The desktop is
    /// a focused element with no window id, so a failed id alone says
    /// nothing: its role has to answer too, and be no window's.
    static func desktopKey(pid: pid_t) -> DesktopKeyHandOver.Key {
        var value: CFTypeRef?
        let error = WorkMeter.shared.ax {
            AXUIElementCopyAttributeValue(
                appElement(pid: pid),
                kAXFocusedWindowAttribute as CFString,
                &value
            )
        }
        guard error == .success, let value,
            CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return error == .noValue ? .nothing : .unanswered }
        let element = value as! AXUIElement
        if let id = windowID(of: element) { return .window(id.raw) }
        let role = attribute(element, kAXRoleAttribute, as: String.self)
        guard let role, role != kAXWindowRole else { return .unanswered }
        return .desktop
    }

    /// Makes a window its app's main window, with no raise and no
    /// activation, so an app in the background takes the key there
    /// the next time it comes forward (#3848). False where it wrote
    /// nothing: a window that is minimized, or did not say.
    static func makeMainUnlessMinimized(_ element: AXUIElement) -> Bool {
        guard
            attribute(element, kAXMinimizedAttribute, as: Bool.self) == false
        else { return false }
        return WorkMeter.shared.ax {
            AXUIElementSetAttributeValue(
                element,
                kAXMainAttribute as CFString,
                kCFBooleanTrue
            ) == .success
        }
    }
}
