import CoreGraphics
import Foundation
let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]]
for w in list {
  let owner = w[kCGWindowOwnerName as String] as? String ?? ""
  let layer = w[kCGWindowLayer as String] as? Int ?? 0
  let name = w[kCGWindowName as String] as? String ?? ""
  let on = w[kCGWindowIsOnscreen as String] as? Bool ?? false
  let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
  if layer != 0 || owner.contains("Widget") || owner.contains("Notification") {
    print(owner, "|", name, "| layer", layer, "| on", on, "| alpha", w[kCGWindowAlpha as String] ?? "", "|", b)
  }
}
