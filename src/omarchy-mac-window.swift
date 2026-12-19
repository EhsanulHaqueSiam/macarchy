// omarchy-mac-window <verb>: window actions Spaceman has no command for.
//
//   close        close the focused window (its close button, like Hyprland's killactive)
//   quit         close it, and quit the app when that was its last window
//   close-others close every other window on screen (windows parked on hidden
//                Spaceman workspaces are off screen and stay open)
//   fullscreen   toggle macOS native fullscreen
//   minimize     minimize the focused window
//   width        print the focused window's width in points
//
// Needs Accessibility. skhd runs it, so it uses skhd's grant; from a plain
// shell it fails with "no Accessibility grant". Built by `make window`.
import AppKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write("omarchy-mac-window: \(message)\n".data(using: .utf8)!)
    exit(1)
}

func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
    var ref: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &ref) == .success else { return nil }
    return ref as? T
}

func frame(_ window: AXUIElement) -> CGRect? {
    guard let p: AXValue = attribute(window, kAXPositionAttribute), let s: AXValue = attribute(window, kAXSizeAttribute)
    else { return nil }
    var origin = CGPoint.zero, size = CGSize.zero
    AXValueGetValue(p, .cgPoint, &origin)
    AXValueGetValue(s, .cgSize, &size)
    return CGRect(origin: origin, size: size)
}

func close(_ window: AXUIElement) {
    if let button: AXUIElement = attribute(window, kAXCloseButtonAttribute) {
        AXUIElementPerformAction(button, kAXPressAction as CFString)
    }
}

/// Standard windows of an app, minimized ones included.
func windows(of pid: pid_t) -> [AXUIElement] {
    let all: [AXUIElement] = attribute(AXUIElementCreateApplication(pid), kAXWindowsAttribute) ?? []
    return all.filter { (attribute($0, kAXSubroleAttribute) as String?) == kAXStandardWindowSubrole }
}

/// Mostly inside some display. Spaceman parks hidden workspaces' windows in a
/// screen corner with almost nothing showing, so they fail this.
func onScreen(_ window: AXUIElement) -> Bool {
    guard let f = frame(window), f.width * f.height > 0,
          (attribute(window, kAXMinimizedAttribute) as Bool?) != true
    else { return false }
    // AX uses top-left origin coordinates; NSScreen bottom-left. Convert each screen.
    let top = NSScreen.screens.first?.frame.maxY ?? 0
    let shown = NSScreen.screens.reduce(0.0) { sum, screen in
        let s = CGRect(x: screen.frame.minX, y: top - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
        let i = s.intersection(f)
        return sum + (i.isNull ? 0 : i.width * i.height)
    }
    return shown >= 0.5 * f.width * f.height
}

guard AXIsProcessTrusted() else { fail("no Accessibility grant (run it from skhd)") }
guard let app = NSWorkspace.shared.frontmostApplication else { fail("no frontmost app") }
let focused: AXUIElement? = attribute(AXUIElementCreateApplication(app.processIdentifier), kAXFocusedWindowAttribute)

switch CommandLine.arguments.dropFirst().first ?? "" {
case "close":
    guard let w = focused else { fail("no focused window") }
    close(w)
case "quit":
    guard let w = focused else { fail("no focused window") }
    let last = windows(of: app.processIdentifier).count <= 1
    close(w)
    if last { app.terminate() }
case "close-others":
    for other in NSWorkspace.shared.runningApplications where other.activationPolicy == .regular {
        for w in windows(of: other.processIdentifier) where onScreen(w) {
            if let f = focused, CFEqual(f, w) { continue }
            close(w)
        }
    }
case "fullscreen":
    guard let w = focused else { fail("no focused window") }
    let on = (attribute(w, "AXFullScreen") as Bool?) ?? false
    AXUIElementSetAttributeValue(w, "AXFullScreen" as CFString, (!on) as CFBoolean)
case "minimize":
    guard let w = focused else { fail("no focused window") }
    AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
case "width":
    guard let w = focused, let f = frame(w) else { fail("no focused window") }
    print(Int(f.width.rounded()))
default:
    fail("usage: omarchy-mac-window close|quit|close-others|fullscreen|minimize|width")
}
