import XCTest
@testable import Flanvas

final class CommandsTests: XCTestCase {
    func testBuildsBridgeCalls() {
        XCTAssertEqual(FlanvasCommands.script("gotoAndPlay", ["intro", ""]),
                       "window.flanvasBridge ? flanvasBridge.call(\"gotoAndPlay\", [\"intro\",\"\"]) : null")
        XCTAssertEqual(FlanvasCommands.json([3, nil, true, 1.5]), "[3,null,true,1.5]")
        XCTAssertEqual(FlanvasCommands.json(["car", ["x": 200]]), "[\"car\",{\"x\":200}]")
        // quotes and newlines can't break out of the call
        XCTAssertEqual(FlanvasCommands.json(["a\"b\nc"]), "[\"a\\\"b\\nc\"]")
    }

    func testReadsResults() {
        let ok = FlanvasCommands.parseResult("{\"ok\":true,\"value\":{\"x\":4}}")
        XCTAssertNil(ok.error)
        XCTAssertEqual((ok.value as? [String: Any])?["x"] as? Int, 4)
        XCTAssertEqual(FlanvasCommands.parseResult("{\"ok\":false,\"error\":\"No instance named \\\"x\\\"\"}").error, "No instance named \"x\"")
        XCTAssertNil(FlanvasCommands.parseResult("{\"ok\":true,\"value\":null}").value)
        XCTAssertEqual(FlanvasCommands.parseResult(nil).error, "The movie isn't loaded (no flanvasBridge in the page)")
    }

    func testReadsMessages() {
        let ev = FlanvasCommands.parseMessage(["type": "event", "name": "tapped", "data": ["scale": 1.2]])
        XCTAssertEqual(ev?.type, "event")
        XCTAssertEqual(ev?.name, "tapped")
        XCTAssertEqual((ev?.data as? [String: Any])?["scale"] as? Double, 1.2)
        XCTAssertEqual(FlanvasCommands.parseMessage("{\"type\":\"ready\",\"info\":{\"width\":550}}")?.info?["width"] as? Int, 550)
        XCTAssertNil(FlanvasCommands.parseMessage("not json"))
    }
}
