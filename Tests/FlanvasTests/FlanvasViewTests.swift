import XCTest
import WebKit
@testable import Flanvas

/// Plays a real exported movie (the "Interactive buttons" tutorial) in a web view and drives it.
final class FlanvasViewTests: XCTestCase {
    func testControlsAMovieAndHearsItsEvents() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "interactive.app", withExtension: "html", subdirectory: "Fixtures"))
        let view = FlanvasView(frame: CGRect(x: 0, y: 0, width: 550, height: 400))
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        #endif

        // queued before the movie is ready, run once it is
        var queuedFrame: Any?
        view.stop("star")
        view.gotoAndStop(5, "star")
        let queued = expectation(description: "queued command ran")
        view.get("star", "currentFrame") { value, _ in queuedFrame = value; queued.fulfill() }

        let ready = expectation(description: "ready")
        var info: [String: Any]?
        view.onReady = { i in info = i; ready.fulfill() }
        view.loadFile(url)
        wait(for: [ready, queued], timeout: 20)
        XCTAssertEqual(info?["width"] as? Int, 550)
        XCTAssertEqual(info?["children"] as? [String], ["playButton", "stopButton", "star"])
        XCTAssertEqual(queuedFrame as? Int, 5)

        let set = expectation(description: "set and get")
        view.set("star", ["x": 100, "alpha": 0.5])
        view.get("star", "x") { value, error in
            XCTAssertNil(error)
            XCTAssertEqual(value as? Int, 100)
            set.fulfill()
        }
        let missing = expectation(description: "error for a missing instance")
        view.get("nope", "x") { value, error in
            XCTAssertNil(value)
            XCTAssertTrue(error?.contains("No instance named \"nope\"") == true)
            missing.fulfill()
        }
        wait(for: [set, missing], timeout: 10)

        // a frame script's movie.emit reaches the app
        let event = expectation(description: "event")
        view.on("starTapped") { name, data in
            XCTAssertEqual(name, "starTapped")
            XCTAssertEqual((data as? [String: Any])?["scale"] as? Double, 1.2)
            event.fulfill()
        }
        view.webView.evaluateJavaScript("flanvasMovie.resolve('star').dispatchEvent(new flanvas.MouseEvent('click'))", completionHandler: nil)
        wait(for: [event], timeout: 10)
    }
}
