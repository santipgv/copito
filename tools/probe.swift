// Prueba: ¿qué ventanas del Dock ve macOS sin permisos? Escribe en probe.txt.
import AppKit
import CoreGraphics

var out = ""
for s in NSScreen.screens {
    out += "screen frame=\(s.frame) visible=\(s.visibleFrame)\n"
}
let list = (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]]) ?? []
for w in list {
    let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
    let layer = w[kCGWindowLayer as String] as? Int ?? 0
    guard owner == "Dock" || layer >= 18 && layer <= 22 else { continue }
    out += "owner=\(owner) layer=\(layer) num=\(w[kCGWindowNumber as String] ?? "?") onscreen=\(w[kCGWindowIsOnscreen as String] ?? "?") alpha=\(w[kCGWindowAlpha as String] ?? "?") name=\(w[kCGWindowName as String] ?? "-") bounds=\(w[kCGWindowBounds as String] ?? "?")\n"
}
let d = UserDefaults(suiteName: "com.apple.dock")
out += "dock orientation=\(d?.string(forKey: "orientation") ?? "bottom") autohide=\(d?.bool(forKey: "autohide") ?? false) tilesize=\(d?.double(forKey: "tilesize") ?? 0) magnification=\(d?.bool(forKey: "magnification") ?? false)\n"
out += "persistent-apps=\((d?.array(forKey: "persistent-apps") ?? []).count) persistent-others=\((d?.array(forKey: "persistent-others") ?? []).count) show-recents=\(d?.object(forKey: "show-recents") ?? "default")\n"
let url = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "probe.txt")
try? out.write(to: url, atomically: true, encoding: .utf8)
print(out)
