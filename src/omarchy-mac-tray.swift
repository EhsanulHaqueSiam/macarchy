import AppKit
import ApplicationServices

// Mirrors third-party menu bar status items into SketchyBar, left of Bluetooth.
// macOS 27 hosts them in MenuBarAgent, which SketchyBar's aliases cannot find,
// and macarchy auto-hides the native bar, so they are never drawn on screen to
// capture. Each item shows its app's icon and a click AXPresses the real item,
// which opens the app's own menu. Runs as a SketchyBar script so it uses
// SketchyBar's Accessibility grant.
func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value as? T
}

func frame(of element: AXUIElement) -> CGRect? {
    guard let position: AXValue = attribute(element, kAXPositionAttribute),
          let size: AXValue = attribute(element, kAXSizeAttribute) else { return nil }
    var point = CGPoint.zero
    var dimensions = CGSize.zero
    guard AXValueGetValue(position, .cgPoint, &point), AXValueGetValue(size, .cgSize, &dimensions),
          dimensions.width > 0, dimensions.height > 0 else { return nil }
    return CGRect(origin: point, size: dimensions)
}

struct StatusItem {
    let element: AXUIElement
    let app: String
    let bundleID: String
    let index: Int
    var id: String { "\(bundleID).\(index)" }
    var name: String { "tray.app.\(id)" }
}

enum TrayError: Error, CustomStringConvertible {
    case missingAccessibility
    case unavailable(String)
    var description: String {
        switch self {
        case .missingAccessibility: "Enable sketchybar in Privacy & Security > Device Control and Data Access."
        case .unavailable(let reason): reason
        }
    }
}

// Arguments go straight to exec, never through a shell. App names are data.
@discardableResult
func sketchybar(_ arguments: [String]) throws -> Data {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(filePath: "/opt/homebrew/bin/sketchybar")
    process.arguments = arguments
    process.standardOutput = output
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw TrayError.unavailable("SketchyBar exited \(process.terminationStatus)") }
    return data
}

func shellQuote(_ value: String) -> String { "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'" }

/// Third-party status items in native order, rightmost first.
@MainActor
func statusItems() -> [StatusItem] {
    guard let host = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first
    else { return [] }
    let root = AXUIElementCreateApplication(host.processIdentifier)
    AXUIElementSetMessagingTimeout(root, 1)
    let windows: [AXUIElement] = attribute(root, kAXWindowsAttribute) ?? []
    var applications: [AXUIElement] = []
    func visit(_ node: AXUIElement, depth: Int) {
        let role: String = attribute(node, kAXRoleAttribute) ?? ""
        if role == kAXApplicationRole { applications.append(node); return }
        guard depth < 4 else { return }
        for child in attribute(node, kAXChildrenAttribute) as [AXUIElement]? ?? [] { visit(child, depth: depth + 1) }
    }
    for window in windows { visit(window, depth: 0) }

    // MenuBarAgent nests the same app node several times; key items by app + x.
    var found: [String: (element: AXUIElement, app: String, bundle: String, x: CGFloat)] = [:]
    for app in applications {
        var pid: pid_t = 0
        AXUIElementGetPid(app, &pid)
        let running = NSRunningApplication(processIdentifier: pid)
        let bundle = running?.bundleIdentifier ?? "pid.\(pid)"
        // The bar already has its own system controls.
        guard !bundle.hasPrefix("com.apple.") else { continue }
        let name = running?.localizedName ?? attribute(app, kAXTitleAttribute) ?? "App"
        let main: AXUIElement? = attribute(app, kAXMenuBarAttribute)
        let bars = (attribute(app, kAXChildrenAttribute) as [AXUIElement]? ?? []).filter {
            (attribute($0, kAXRoleAttribute) as String?) == kAXMenuBarRole && (main == nil || !CFEqual($0, main))
        }
        for bar in bars {
            for item in attribute(bar, kAXChildrenAttribute) as [AXUIElement]? ?? [] {
                guard let bounds = frame(of: item), bounds.height < 80 else { continue }
                found["\(bundle)@\(Int(bounds.minX))"] = (item, name, bundle, bounds.minX)
            }
        }
    }
    var perBundle: [String: Int] = [:]
    return found.values.sorted { $0.x > $1.x }.map { entry in
        let index = perBundle[entry.bundle, default: 0]
        perBundle[entry.bundle] = index + 1
        return StatusItem(element: entry.element, app: entry.app, bundleID: entry.bundle, index: index)
    }
}

/// Adds, updates and removes tray.app.* items. Never uses --reorder: SketchyBar
/// 2.24.1 overflows a stack buffer in handle_domain_order on long lists.
func synchronize(_ items: [StatusItem]) throws {
    let bar = try JSONSerialization.jsonObject(with: sketchybar(["--query", "bar"])) as? [String: Any]
    let current = (bar?["items"] as? [String] ?? []).filter { $0.hasPrefix("tray.app.") }
    let wanted = items.map(\.name)
    guard current != wanted else { return }
    // Right items are laid out leftward in insertion order, and Bluetooth is the
    // last fixed one, so re-adding rightmost-first lands them left of it in native order.
    var arguments = current.flatMap { ["--remove", $0] }
    let tray = NSHomeDirectory() + "/.local/bin/omarchy-mac-tray"
    for item in items {
        arguments += ["--add", "item", item.name, "right",
                      "--set", item.name, "width=20", "padding_left=2", "padding_right=2",
                      "icon.drawing=off", "label.drawing=off", "background.drawing=on",
                      "background.color=0x00000000", "background.image=app.\(item.bundleID)",
                      "background.image.scale=0.5",
                      "click_script=\(shellQuote(tray)) click \(shellQuote(item.id))"]
    }
    try sketchybar(arguments)
}

@main
struct NativeTray {
    @MainActor
    static func main() {
        // Connects to the window server; AppKit lookups assert without it.
        _ = NSApplication.shared
        let command = CommandLine.arguments.dropFirst().first ?? "sync"
        do {
            guard AXIsProcessTrusted() else { throw TrayError.missingAccessibility }
            let items = statusItems()
            switch command {
            case "sync":
                try synchronize(items)
            case "click":
                guard CommandLine.arguments.count == 3,
                      let item = items.first(where: { $0.id == CommandLine.arguments[2] }) else {
                    throw TrayError.unavailable("That app's menu is no longer available.")
                }
                let result = AXUIElementPerformAction(item.element, kAXPressAction as CFString)
                // The menu is modal, so AXPress times out (cannotComplete) while it is open.
                guard result == .success || result == .cannotComplete else {
                    throw TrayError.unavailable("Cannot open \(item.app)'s menu (AX \(result.rawValue)).")
                }
            case "list":
                for item in items { print(item.id, item.app, separator: "\t") }
            default:
                throw TrayError.unavailable("Usage: omarchy-mac-tray [sync | list | click ID]")
            }
        } catch {
            fputs("Native tray: \(error)\n", stderr)
            exit(1)
        }
    }
}
