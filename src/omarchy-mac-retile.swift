// omarchy-mac-retile <window-id>: tile a window AeroSpace floated by mistake.
//
// AeroSpace floats any window without an enabled fullscreen button, taking it
// for a dialog. On macOS 27 the main windows of Notes, Maps, Music and TV expose
// no fullscreen button at all, so they opened as small floats instead of filling
// their tile as on Omarchy. A real dialog differs in ways that survive this:
//   main window (Maps, Notes)  AXStandardWindow, minimize + zoom on, resizable
//   Open/Save panel            no window buttons at all
//   app Settings window        AXDialog, minimize off
//   Calculator                 zoom off, fixed size
// So a float that looks like a main window is tiled; everything else is left.
//
// omarchy-mac-dwindle runs it for each new window that matched no float rule.
// Needs Accessibility: run from AeroSpace's callback it uses AeroSpace's grant.
// Built by `make retile` into ~/.local/bin.
import AppKit

@_silgen_name("_AXUIElementGetWindow")
func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

func aerospace(_ args: String...) -> String {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/aerospace")
    p.arguments = args
    p.standardOutput = out
    p.standardError = FileHandle.nullDevice
    p.standardInput = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return "" }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

func attr(_ e: AXUIElement, _ a: String) -> CFTypeRef? {
    var r: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, a as CFString, &r) == .success ? r : nil
}

func enabled(_ window: AXUIElement, _ button: String) -> Bool {
    guard let b = attr(window, button) else { return false }
    return (attr(b as! AXUIElement, kAXEnabledAttribute) as? Bool) == true
}

guard CommandLine.arguments.count == 2, let id = CGWindowID(CommandLine.arguments[1]) else {
    FileHandle.standardError.write("usage: omarchy-mac-retile <window-id>\n".data(using: .utf8)!)
    exit(2)
}

// "<layout> <pid>" for this window, from AeroSpace's own list.
let me = aerospace("list-windows", "--all", "--format", "%{window-id} %{window-layout} %{app-pid}")
    .split(separator: "\n").map { $0.split(separator: " ") }
    .first { $0.first.map(String.init) == "\(id)" }
guard let me, me.count == 3, me[1] == "floating", let pid = pid_t(me[2]) else { exit(0) }

let windows = attr(AXUIElementCreateApplication(pid), kAXWindowsAttribute) as? [AXUIElement] ?? []
guard let window = windows.first(where: { var wid: CGWindowID = 0; return _AXUIElementGetWindow($0, &wid) == .success && wid == id })
else { exit(0) }

var resizable = DarwinBoolean(false)
AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &resizable)
let mainWindow = (attr(window, kAXSubroleAttribute) as? String) == kAXStandardWindowSubrole
    && enabled(window, kAXMinimizeButtonAttribute)
    && enabled(window, kAXZoomButtonAttribute)
    && resizable.boolValue
if mainWindow { _ = aerospace("layout", "--window-id", "\(id)", "tiling") }
