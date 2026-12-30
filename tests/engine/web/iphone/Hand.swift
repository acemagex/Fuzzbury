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

  @MainActor func testObey() {
    continueAfterFailure = true
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    func point(_ x: Double, _ y: Double) -> XCUICoordinate {
      return safari.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: x, dy: y))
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
        safari.activate()
        said = "\(Int(safari.frame.width)) \(Int(safari.frame.height))"
      case "tap": point(n[0], n[1]).tap()
      case "twice": point(n[0], n[1]).doubleTap()
      case "stroke": point(n[0], n[1]).press(forDuration: 0.05, thenDragTo: point(n[2], n[3]))
      case "turn":
        XCUIDevice.shared.orientation = words[2] == "left" ? .landscapeLeft : words[2] == "right" ? .landscapeRight : .portrait
      case "home": XCUIDevice.shared.press(.home)
      case "tree": said = safari.debugDescription
      case "stop": return
      default: said = "what?"
      }
      answer("\(done) \(said)")
    }
  }
}
