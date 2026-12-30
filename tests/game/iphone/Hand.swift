import XCTest

// The hand on the phone. It does one simple thing after the other, and simulator.js says what. To the
// phone these are fingers on the glass, so Safari takes them for the player's own.
//
// They talk through two files beside this one: order.txt ("7 tap 195 420") and answer.txt ("7 ok").
// A program in the simulator can read and write the Mac's own files.
final class Hand: XCTestCase {
  let desk = URL(fileURLWithPath: #filePath).deletingLastPathComponent()

  func answer(_ text: String) {
    try? text.write(to: desk.appendingPathComponent("answer.txt"), atomically: true, encoding: .utf8)
  }

  // The first thing with one of these names that a finger can reach, the names in their order.
  @MainActor func reach(_ names: [String], in app: XCUIApplication) -> XCUIElement? {
    for name in names {
      let all = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR identifier == %@", name, name))
      for i in 0..<min(all.count, 8) {
        let one = all.element(boundBy: i)
        if one.exists && one.isHittable { return one }
      }
    }
    return nil
  }

  @MainActor func testObey() {
    continueAfterFailure = true
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    let board = XCUIApplication(bundleIdentifier: "com.apple.springboard") // the home screen
    // A page on the home screen runs in a program of Apple's that can't be asked by name. The home screen's
    // own points are the same ones, whatever lies on top of it.
    var glass = safari
    func point(_ x: Double, _ y: Double) -> XCUICoordinate {
      return glass.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: x, dy: y))
    }
    var done = "0"
    answer("0 ready")
    while true {
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
      usleep(20_000)
      guard let order = try? String(contentsOf: desk.appendingPathComponent("order.txt"), encoding: .utf8) else { continue }
      let words = order.split(separator: " ").map { String($0) }
      guard words.count > 1, words[0] != done else { continue }
      done = words[0]
      let n = words.dropFirst(2).compactMap { Double($0) }
      var said = "ok"
      switch words[1] {
      case "front":
        glass = safari
        safari.activate()
        said = "\(Int(safari.frame.width)) \(Int(safari.frame.height))"
      case "board": // for our own app: XCUITest would wait for a game to stand still before it touches it
        glass = board
        said = "\(Int(board.frame.width)) \(Int(board.frame.height))"
      case "tap": point(n[0], n[1]).tap()
      case "twice": point(n[0], n[1]).doubleTap()
      case "stroke": point(n[0], n[1]).press(forDuration: 0.05, thenDragTo: point(n[2], n[3]))
      case "turn":
        XCUIDevice.shared.orientation = words[2] == "left" ? .landscapeLeft : words[2] == "right" ? .landscapeRight
          : words[2] == "down" ? .portraitUpsideDown : .portrait
      case "home":
        XCUIDevice.shared.press(.home)
        glass = board
      case "press": // press safari 5 Add to Home Screen|Add: looks for so many seconds
        let app = words[2] == "board" ? board : safari
        let names = words.dropFirst(4).joined(separator: " ").components(separatedBy: "|")
        let end = Date(timeIntervalSinceNow: Double(words[3]) ?? 5)
        var found: XCUIElement?
        repeat { found = reach(names, in: app) } while found == nil && Date() < end
        if let one = found {
          said = "pressed \(one.elementType.rawValue) '\(one.label)' '\(one.identifier)' \(one.frame)"
          one.tap()
        } else { said = "none" }
      case "tree": said = (words.count > 2 && words[2] == "board" ? board : safari).debugDescription
      case "stop": return
      default: said = "what?"
      }
      answer("\(done) \(said)")
    }
  }
}
