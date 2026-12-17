// omarchy-mac-mouse: Omarchy's mouse bindings (SUPER + mouse) on AeroSpace.
//
//   ⌥-drag        floating: moves it.
//                 tiled:    lifts it out of the layout (the other tiles close
//                           the gap), and on release drops it into the tile
//                           under the pointer, on the side the pointer is on.
//   ⌥-right-drag  floating: resizes it from the corner nearest the grab.
//                 tiled:    the split edge nearest the grab follows the pointer
//                           (through `aerospace resize`).
//   ⌥-scroll      next / previous workspace (Omarchy's SUPER + wheel).
//   ⌥⌘-scroll     next / previous window in the group (SUPER + ALT + wheel).
//
// Why not Easy Move+Resize: AeroSpace follows a mouse move or resize of a tiled
// window only while NSEvent.pressedMouseButtons == 1 (mouse.swift upstream).
// A ⌥-drag tool has to swallow the click, so AeroSpace sees no button, treats
// every frame change as foreign and snaps the tile straight back. Driving
// AeroSpace's own commands instead is what makes tiles behave.
//
// Needs Accessibility. AeroSpace starts it (after-startup-command), so it runs
// as AeroSpace's child and uses AeroSpace's grant; it exits when AeroSpace
// quits, and the next AeroSpace start launches a fresh one.
// Built by `make mouse` into ~/.local/bin.
import AppKit

@_silgen_name("_AXUIElementGetWindow")
func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

let aerospacePath = "/opt/homebrew/bin/aerospace"

// Debugging: `touch ~/Library/Logs/omarchy-mac-mouse.log` and the helper appends
// what it does there (checked at start; restart it to pick the file up).
let logFile = FileHandle(forWritingAtPath: NSHomeDirectory() + "/Library/Logs/omarchy-mac-mouse.log")
func log(_ s: @autoclosure () -> String) {
    guard let logFile else { return }
    logFile.seekToEndOfFile()
    logFile.write("\(Date().timeIntervalSince1970) \(s())\n".data(using: .utf8)!)
}
let liftThreshold: CGFloat = 6 // points of travel before a tile lifts; a plain ⌥-click only focuses

@discardableResult
func aerospace(_ args: String...) -> String {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: aerospacePath)
    p.arguments = args
    p.standardOutput = out
    p.standardError = logFile ?? FileHandle.nullDevice
    p.standardInput = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return "" }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    if p.terminationStatus != 0 { log("aerospace \(args.joined(separator: " ")) exited \(p.terminationStatus)") }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

/// AeroSpace's view of one window.
struct Managed { let layout: String; let workspace: String }

func managedWindows() -> [CGWindowID: Managed] {
    var map: [CGWindowID: Managed] = [:]
    for line in aerospace("list-windows", "--all", "--format", "%{window-id} %{window-layout} %{workspace}").split(separator: "\n") {
        let f = line.split(separator: " ", maxSplits: 2).map(String.init)
        if f.count == 3, let id = CGWindowID(f[0]) { map[id] = Managed(layout: f[1], workspace: f[2]) }
    }
    return map
}

struct OnScreen { let id: CGWindowID; let pid: pid_t; let frame: CGRect }

/// Normal and floating-level windows on screen, front to back, in global top-left coordinates
/// (the same space as CGEvent locations). JankyBorders' overlays are skipped.
func onScreenWindows() -> [OnScreen] {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    return list.compactMap { w in
        guard [0, 3].contains(w[kCGWindowLayer as String] as? Int), // normal and floating level (PiP)
              (w[kCGWindowOwnerName as String] as? String) != "borders",
              let id = w[kCGWindowNumber as String] as? CGWindowID,
              let pid = w[kCGWindowOwnerPID as String] as? pid_t,
              let b = w[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: b)
        else { return nil }
        return OnScreen(id: id, pid: pid, frame: frame)
    }
}

func axWindow(pid: pid_t, id: CGWindowID) -> AXUIElement? {
    var ref: CFTypeRef?
    guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &ref) == .success,
          let windows = ref as? [AXUIElement] else { return nil }
    return windows.first { var wid: CGWindowID = 0; return _AXUIElementGetWindow($0, &wid) == .success && wid == id }
}

func setOrigin(_ w: AXUIElement, _ p: CGPoint) {
    var p = p
    AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &p)!)
}

func setSize(_ w: AXUIElement, _ s: CGSize) {
    var s = s
    AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &s)!)
}

enum Mode { case move, resize }

/// One ⌥-drag, from button down to button up. Lives on `queue` only.
struct Drag {
    let mode: Mode
    let win: OnScreen
    let ax: AXUIElement
    let tiled: Bool
    let start: CGPoint
    let growRight: Bool // the right edge follows the pointer (else the left one)
    let growDown: Bool  // the bottom edge follows the pointer (else the top one)
    var lifted = false
    var applied = CGPoint.zero // tiled resize: travel already sent to AeroSpace
}

let queue = DispatchQueue(label: "omarchy-mac-mouse")
var drag: Drag?

func begin(_ mode: Mode, _ win: OnScreen, at p: CGPoint) {
    guard let ax = axWindow(pid: win.pid, id: win.id) else { log("begin: no AX window for \(win.id)"); drag = nil; return }
    let managed = managedWindows()
    let me = managed[win.id]
    let tiled = me.map { $0.layout != "floating" } ?? false
    var right = p.x > win.frame.midX, down = p.y > win.frame.midY
    if tiled, let me {
        // Like Hyprland, the edge nearest the grab follows the pointer, unless it
        // is an outer edge of the layout (nothing to push): then the other one does.
        let tiles = onScreenWindows().filter { managed[$0.id].map { $0.workspace == me.workspace && $0.layout != "floating" } ?? false }
        let area = tiles.reduce(win.frame) { $0.union($1.frame) }
        let inner = { (a: CGFloat, b: CGFloat) in abs(a - b) > 4 }
        if right && !inner(win.frame.maxX, area.maxX) { right = false } else if !right && !inner(win.frame.minX, area.minX) { right = true }
        if down && !inner(win.frame.maxY, area.maxY) { down = false } else if !down && !inner(win.frame.minY, area.minY) { down = true }
    }
    drag = Drag(mode: mode, win: win, ax: ax, tiled: tiled, start: p, growRight: right, growDown: down)
    log("begin \(mode) \(win.id) tiled=\(tiled) at \(p)")
    aerospace("focus", "--window-id", "\(win.id)") // Hyprland focuses what you grab
    AXUIElementPerformAction(ax, kAXRaiseAction as CFString)
}

func update(_ p: CGPoint) {
    guard var d = drag else { return }
    let dx = p.x - d.start.x, dy = p.y - d.start.y
    switch (d.mode, d.tiled) {
    case (.move, true) where !d.lifted:
        guard hypot(dx, dy) >= liftThreshold else { return }
        log("lift \(d.win.id)")
        aerospace("layout", "--window-id", "\(d.win.id)", "floating")
        setSize(d.ax, d.win.frame.size) // floating restores an older size; keep the tile's
        AXUIElementPerformAction(d.ax, kAXRaiseAction as CFString)
        d.lifted = true
        fallthrough
    case (.move, _):
        setOrigin(d.ax, CGPoint(x: d.win.frame.minX + dx, y: d.win.frame.minY + dy))
    case (.resize, false):
        var f = d.win.frame
        if d.growRight { f.size.width += dx } else { f.origin.x += dx; f.size.width -= dx }
        if d.growDown { f.size.height += dy } else { f.origin.y += dy; f.size.height -= dy }
        f.size.width = max(f.width, 120); f.size.height = max(f.height, 80)
        setOrigin(d.ax, f.origin)
        setSize(d.ax, f.size)
    case (.resize, true):
        // `resize width +n` grows the tile and shrinks its neighbours; the sign
        // makes the edge picked in begin() follow the pointer.
        let w = Int(dx - d.applied.x), h = Int(dy - d.applied.y)
        if w != 0 { aerospace("resize", "--window-id", "\(d.win.id)", "width", signed(d.growRight ? w : -w)); d.applied.x += CGFloat(w) }
        if h != 0 { aerospace("resize", "--window-id", "\(d.win.id)", "height", signed(d.growDown ? h : -h)); d.applied.y += CGFloat(h) }
    }
    drag = d
}

func signed(_ n: Int) -> String { n > 0 ? "+\(n)" : "\(n)" }

func finish(_ p: CGPoint) {
    update(p)
    guard let d = drag else { log("finish: no drag"); return }
    drag = nil
    log("finish \(d.mode) \(d.win.id) lifted=\(d.lifted) at \(p)")
    guard d.mode == .move else { return }
    let id = "\(d.win.id)"
    let ws = aerospace("list-workspaces", "--monitor", "mouse", "--visible")
    let managed = managedWindows()
    if let from = managed[d.win.id]?.workspace, !ws.isEmpty, from != ws {
        aerospace("move-node-to-workspace", "--window-id", id, ws)
    }
    guard d.lifted else { return }

    // The tile under the pointer, by AeroSpace's tree rather than z-order: the
    // lifted window itself, and any other float, sits on top of it.
    let tiles = Set(managed.filter { $0.key != d.win.id && $0.value.workspace == ws && $0.value.layout.hasSuffix("tiles") }.keys)
    let target = onScreenWindows().first { tiles.contains($0.id) && $0.frame.contains(p) }
    if let t = target { aerospace("focus", "--window-id", "\(t.id)") } // re-tiling lands next to the focused tile
    aerospace("layout", "--window-id", id, "tiling")
    if let t = target {
        // Nest with the target like Hyprland's dwindle (omarchy-mac-dwindle does
        // the same for new windows), then put it on the side the pointer is on.
        let parent = { managedWindows()[d.win.id]?.layout ?? "" }
        if tiles.count == 1 {
            // Just the two of them: split the target along its long side, as
            // dwindle does. Deeper down the normalization fixes the axis.
            aerospace("layout", "--window-id", id, t.frame.width >= t.frame.height ? "h_tiles" : "v_tiles")
        } else {
            switch parent() {
            case "h_tiles": aerospace("join-with", "--window-id", id, "left")
            case "v_tiles": aerospace("join-with", "--window-id", id, "up")
            default: break
            }
        }
        switch parent() {
        case "h_tiles" where p.x < t.frame.midX: aerospace("swap", "--window-id", id, "left")
        case "v_tiles" where p.y < t.frame.midY: aerospace("swap", "--window-id", id, "up")
        default: break
        }
    }
    aerospace("focus", "--window-id", id)
}

// --- event tap: runs on the main thread, must stay fast; work goes to `queue`.

/// The drag in progress, as the tap sees it: which drag and up events it owns.
var active: (mode: Mode, dragged: CGEventType, up: CGEventType)?
var pending: CGPoint?
let pendingLock = NSLock()

/// Coalesce drag events: only the newest pointer position is worth an AX call.
func post(_ p: CGPoint) {
    pendingLock.lock(); let idle = pending == nil; pending = p; pendingLock.unlock()
    guard idle else { return }
    queue.async {
        pendingLock.lock(); let p = pending; pending = nil; pendingLock.unlock()
        if let p { update(p) }
    }
}

var tap: CFMachPort?

// ⌥-scroll state. A wheel steps once per notch; a trackpad or Magic Mouse swipe
// is a stream of tiny deltas plus momentum, so it steps once per gesture.
var scrollSum = 0.0
var scrollStepped = false

/// One ⌥-scroll event; true when it was ours (and is swallowed).
func scroll(_ event: CGEvent) -> Bool {
    let f = event.flags
    guard f.contains(.maskAlternate), !f.contains(.maskControl) else { return false }
    let group = f.contains(.maskCommand)
    let continuous = event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
    var dy = continuous ? event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
                        : Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis1))
    // Natural scrolling flips the reported delta; Omarchy's binding is on the wheel itself.
    if NSEvent(cgEvent: event)?.isDirectionInvertedFromDevice == true { dy = -dy }
    if continuous {
        if event.getIntegerValueField(.scrollWheelEventMomentumPhase) != 0 { return true }
        if event.getIntegerValueField(.scrollWheelEventScrollPhase) == 1 { scrollSum = 0; scrollStepped = false } // began
        scrollSum += dy
        guard !scrollStepped, abs(scrollSum) >= 30 else { return true }
        scrollStepped = true
        dy = scrollSum
    }
    guard dy != 0 else { return true }
    let forward = dy < 0 // wheel down: Hyprland's mouse_down
    log("scroll \(group ? "group" : "workspace") \(forward ? "forward" : "back") dy=\(dy) continuous=\(continuous)")
    queue.async {
        if group { aerospace("focus", "--boundaries-action", "wrap-around-the-workspace", forward ? "dfs-next" : "dfs-prev") }
        else { aerospace("workspace", "--no-stdin", forward ? "next" : "prev") } // next/prev read stdin unless told not to
    }
    return true
}

/// Ends the drag in progress where the pointer is now. For a drag whose button-up
/// never reached the tap (it is switched off while macOS thinks it is slow): left
/// active, the tap would keep swallowing that button's events and break clicks.
func endActive() {
    guard active != nil else { return }
    active = nil
    let p = CGEvent(source: nil)?.location ?? .zero
    queue.async { finish(p) }
}

let callback: CGEventTapCallBack = { _, type, event, _ in
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
        log("tap disabled (\(type.rawValue))")
        endActive()
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        return Unmanaged.passUnretained(event)
    case .leftMouseDown, .rightMouseDown:
        endActive() // a new press means the last drag's button-up was lost
        let f = event.flags
        guard f.contains(.maskAlternate), !f.contains(.maskCommand), !f.contains(.maskControl) else { break }
        let p = event.location
        guard let win = onScreenWindows().first(where: { $0.frame.contains(p) }) else { log("down: no window at \(p)"); break }
        let mode: Mode = type == .leftMouseDown ? .move : .resize
        active = type == .leftMouseDown ? (mode, .leftMouseDragged, .leftMouseUp) : (mode, .rightMouseDragged, .rightMouseUp)
        queue.async { begin(mode, win, at: p) }
        return nil
    case .leftMouseDragged, .rightMouseDragged:
        guard active?.dragged == type else { break }
        post(event.location)
        return nil
    case .scrollWheel:
        if active == nil, scroll(event) { return nil }
    case .leftMouseUp, .rightMouseUp:
        guard let a = active, a.up == type else { break }
        active = nil
        let p = event.location
        queue.async { finish(p) }
        return nil
    default: break
    }
    return Unmanaged.passUnretained(event)
}

// Launched from an AeroSpace callback, it inherits AEROSPACE_WINDOW_ID and
// friends, which the aerospace CLI takes as the target of every command: a
// stale window id made `workspace prev` relative to whatever window it named.
for key in ProcessInfo.processInfo.environment.keys where key.hasPrefix("AEROSPACE_") { unsetenv(key) }

guard AXIsProcessTrusted() else {
    FileHandle.standardError.write("omarchy-mac-mouse: no Accessibility grant (start it from AeroSpace)\n".data(using: .utf8)!)
    exit(1)
}

let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp, .rightMouseDragged, .scrollWheel]
tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                        eventsOfInterest: types.reduce(0) { $0 | (CGEventMask(1) << $1.rawValue) },
                        callback: callback, userInfo: nil)
guard let tap else {
    FileHandle.standardError.write("omarchy-mac-mouse: could not create the event tap\n".data(using: .utf8)!)
    exit(1)
}
CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
CGEvent.tapEnable(tap: tap, enable: true)

// Exit with AeroSpace: its grant is ours, and its next start launches a fresh copy.
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { n in
    let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    if app?.bundleIdentifier == "bobko.aerospace" { exit(0) }
}

NSApplication.shared.setActivationPolicy(.prohibited)
NSApplication.shared.run()
