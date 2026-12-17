// omarchy-mac-float <dw> <dh>: grow (+) or shrink (-) the focused FLOATING
// window by that many points, top-left anchored like Hyprland's resizeactive.
//
// AeroSpace's `resize` refuses floating windows (nikitabobko/AeroSpace#9), so
// every ⌥-/⌥= binding runs `resize` first and then this. A tiled window is
// left alone here: AeroSpace already resized it.
//
// Needs Accessibility. Run by AeroSpace's exec-and-forget it inherits
// AeroSpace's grant. Built by `make float` into ~/.local/bin.
import AppKit

let delta = CommandLine.arguments.dropFirst().compactMap(Double.init)
guard delta.count == 2 else {
    FileHandle.standardError.write("usage: omarchy-mac-float <dw> <dh>\n".data(using: .utf8)!)
    exit(2)
}

let aerospace = Process()
let out = Pipe()
aerospace.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/aerospace")
aerospace.arguments = ["list-windows", "--focused", "--format", "%{window-layout}"]
aerospace.standardOutput = out
try? aerospace.run()
aerospace.waitUntilExit()
let layout = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
guard layout.trimmingCharacters(in: .whitespacesAndNewlines) == "floating" else { exit(0) }

guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { exit(1) }
var ref: CFTypeRef?
guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute as CFString, &ref) == .success
else { exit(1) }
let window = ref as! AXUIElement

var size = CGSize.zero
guard AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &ref) == .success,
      AXValueGetValue(ref as! AXValue, .cgSize, &size)
else { exit(1) }
size.width = max(100, size.width + delta[0])
size.height = max(100, size.height + delta[1])
exit(AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!) == .success ? 0 : 1)
