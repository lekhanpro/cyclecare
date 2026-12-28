import XCTest

/// Follows orders from files in /tmp/cyclecare-finger, one after the other:
/// 0.json is answered in 0.out.json. A simulator shares the disk of its Mac.
final class Finger: XCTestCase {
  let folder = URL(fileURLWithPath: "/tmp/cyclecare-finger")
  let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

  func testFollow() throws {
    continueAfterFailure = true
    var n = 0
    while true {
      let order = folder.appendingPathComponent("\(n).json")
      guard let data = try? Data(contentsOf: order),
        let what = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
      else {
        Thread.sleep(forTimeInterval: 0.04)
        continue
      }
      var answer: [String: Any] = [:]
      let name = what["do"] as? String ?? ""
      if name != "quit" { answer = follow(name, what) }
      let out = try JSONSerialization.data(withJSONObject: answer)
      try out.write(to: folder.appendingPathComponent("\(n).out.json"), options: .atomic)
      if name == "quit" { return }
      n += 1
    }
  }

  func app(_ what: [String: Any]) -> XCUIApplication {
    guard let id = what["app"] as? String else { return home }
    return XCUIApplication(bundleIdentifier: id)
  }

  func at(_ x: Any?, _ y: Any?) -> XCUICoordinate {
    home.coordinate(withNormalizedOffset: .zero)
      .withOffset(CGVector(dx: (x as? Double) ?? 0, dy: (y as? Double) ?? 0))
  }

  /// XCTest ends the whole test when it looks into an app that is not there.
  func runs(_ what: [String: Any]) -> Bool {
    what["app"] == nil || app(what).state == .runningForeground
  }

  func elements(_ what: [String: Any]) -> [XCUIElement] {
    if !runs(what) { return [] }
    let words = what["label"] as? String ?? ""
    let test = (what["exact"] as? Bool ?? false)
      ? NSPredicate(format: "label ==[c] %@ OR identifier == %@", words, words)
      : NSPredicate(format: "label CONTAINS[c] %@ OR identifier == %@", words, words)
    let all = app(what).descendants(matching: .any).matching(test)
    return (0..<min(all.count, 12)).map { all.element(boundBy: $0) }
  }

  func frame(_ e: XCUIElement) -> [String: Any] {
    let f = e.frame
    return [
      "label": e.label, "type": Int(e.elementType.rawValue), "value": "\(e.value ?? "")",
      "x": f.minX.isFinite ? f.minX : -1, "y": f.minY.isFinite ? f.minY : -1,
      "w": f.width.isFinite ? f.width : 0, "h": f.height.isFinite ? f.height : 0,
    ]
  }

  func follow(_ name: String, _ what: [String: Any]) -> [String: Any] {
    switch name {
    case "tap":
      at(what["x"], what["y"]).tap()
    case "hold":
      at(what["x"], what["y"]).press(forDuration: what["seconds"] as? Double ?? 1)
    case "swipe":
      at(what["x1"], what["y1"]).press(
        forDuration: 0.05, thenDragTo: at(what["x2"], what["y2"]),
        withVelocity: XCUIGestureVelocity(what["speed"] as? Double ?? 500),
        thenHoldForDuration: what["hold"] as? Double ?? 0)
    case "find":
      let end = Date().addingTimeInterval(what["wait"] as? Double ?? 0)
      var found = elements(what)
      while found.isEmpty && Date() < end {
        Thread.sleep(forTimeInterval: 0.3)
        found = elements(what)
      }
      return ["found": found.map(frame)]
    case "tree":
      return ["tree": runs(what) ? app(what).debugDescription : "not in front"]
    case "type":
      if runs(what) { app(what).typeText(what["text"] as? String ?? "") }
    case "picture":
      let png = XCUIScreen.main.screenshot().pngRepresentation
      do { try png.write(to: URL(fileURLWithPath: what["file"] as! String)) } catch {
        return ["error": "\(error)"]
      }
    case "home":
      XCUIDevice.shared.press(.home)
    case "launch":
      app(what).launch()
    case "activate":
      app(what).activate()
    case "terminate":
      app(what).terminate()
    case "open":
      XCUIDevice.shared.system.open(URL(string: what["url"] as! String)!)
    case "state":
      return ["state": app(what).state.rawValue]
    case "turn":
      XCUIDevice.shared.orientation = (what["way"] as? String) == "left" ? .landscapeLeft : .portrait
    default:
      return ["error": "unknown order \(name)"]
    }
    return ["ok": true]
  }
}
