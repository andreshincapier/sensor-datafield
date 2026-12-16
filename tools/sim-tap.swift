// Used by tools/sim-tap.sh: sim-tap <pid> <window-number> <window-height> <x> <y> clicks at (x, y)
// points from the top left of the window frame. The click is built as an NSEvent for that window and
// posted only to process <pid> (the simulator): the pointer does not move, the simulator is not
// brought to the front and no other application receives anything. A plain CGEvent posted the same
// way is ignored by the simulator; one that names the window gets through.
import Cocoa

let a = CommandLine.arguments
guard a.count >= 6, let pid = Int32(a[1]), let wid = Int(a[2]), let wh = Double(a[3]), let x = Double(a[4]), let y = Double(a[5]) else {
    print("usage: sim-tap <pid> <window-number> <window-height> <x> <y>")
    exit(2)
}
let loc = NSPoint(x: x, y: wh - y)      // window base coordinates: origin at the bottom left
let n = Int(Date().timeIntervalSince1970) % 100000
var ok = 0
for type in [NSEvent.EventType.mouseMoved, NSEvent.EventType.leftMouseDown, NSEvent.EventType.leftMouseUp] {
    if let e = NSEvent.mouseEvent(with: type, location: loc, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                  windowNumber: wid, context: nil, eventNumber: n, clickCount: 1, pressure: (type == .leftMouseUp) ? 0 : 1),
       let c = e.cgEvent {
        c.postToPid(pid)
        ok += 1
    }
    usleep(90_000)
}
print("posted \(ok) events at \(x),\(y) of window \(wid)")
