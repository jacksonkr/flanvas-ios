import WebKit
#if canImport(UIKit)
import UIKit
public typealias FlanvasPlatformView = UIView
#else
import AppKit
public typealias FlanvasPlatformView = NSView
#endif

/// Shows a Flanvas Studio movie (File > Export for apps) and lets the app control it.
///
///     let movie = FlanvasView()
///     movie.loadResource("intro.app")                 // intro.app.html in the app bundle
///     movie.gotoAndPlay("start")
///     movie.stop("car.wheel1")                        // instances by instance name, dotted from the root
///     movie.set("car", ["x": 200, "alpha": 0.5])
///     movie.get("car", "x") { value, error in }
///     movie.on("finished") { name, data in }          // a frame script ran movie.emit('finished', data)
///
/// Commands sent before the movie is ready are queued and run once it is.
/// Callbacks and event handlers run on the main thread. Works from Objective-C too.
@objc(FlanvasView)
open class FlanvasView: FlanvasPlatformView {
    public typealias EventHandler = (_ name: String, _ data: Any?) -> Void
    public typealias ResultHandler = (_ value: Any?, _ error: String?) -> Void

    /// The web view the movie plays in.
    @objc public let webView: WKWebView

    /// True once the movie has loaded and can take commands.
    @objc public private(set) var isReady = false

    /// Shows what's behind the view instead of the movie's background color.
    @objc public var isTransparent = false {
        didSet { applyTransparency() }
    }

    /// Called when the movie is ready, with a summary of it (size, frames, labels, named instances).
    @objc public var onReady: ((_ info: [String: Any]?) -> Void)?
    /// Called for script errors in the movie and for failed commands that have no callback.
    @objc public var onError: ((_ message: String) -> Void)?

    private var pending: [(String, ResultHandler?)] = []
    private var handlers: [String: [EventHandler]] = [:]

    public override init(frame: CGRect) {
        let config = WKWebViewConfiguration()
        #if canImport(UIKit)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        #endif
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(frame: frame)
        config.userContentController.add(WeakMessageHandler(self), name: "flanvas")
        setUp()
    }

    public required init?(coder: NSCoder) {
        let config = WKWebViewConfiguration()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(coder: coder)
        config.userContentController.add(WeakMessageHandler(self), name: "flanvas")
        setUp()
    }

    @objc public convenience init() { self.init(frame: .zero) }

    deinit {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "flanvas")
    }

    private func setUp() {
        webView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        #if canImport(UIKit)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        #endif
        applyTransparency()
    }

    // MARK: Loading

    /// Loads an exported movie from the app bundle, e.g. `loadResource("intro.app")` for intro.app.html.
    @objc(loadResource:bundle:) public func loadResource(_ name: String, bundle: Bundle = .main) {
        let base = name.hasSuffix(".html") ? String(name.dropLast(5)) : name
        guard let url = bundle.url(forResource: base, withExtension: "html") else {
            onError?("No \(base).html in the bundle")
            return
        }
        loadFile(url)
    }

    /// Loads an exported movie from a file.
    @objc(loadFile:) public func loadFile(_ url: URL) {
        isReady = false
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    /// Loads an exported movie's HTML directly.
    @objc(loadHTML:baseURL:) public func loadHTML(_ html: String, baseURL: URL? = nil) {
        isReady = false
        webView.loadHTMLString(html, baseURL: baseURL)
    }

    // MARK: Timeline commands (path "" is the main timeline)

    @objc(play:) public func play(_ path: String = "") { run("play", [path]) }
    @objc(stop:) public func stop(_ path: String = "") { run("stop", [path]) }
    /// frame: a frame number (from 1) or a frame label.
    @objc(gotoAndPlay:path:) public func gotoAndPlay(_ frame: Any, _ path: String = "") { run("gotoAndPlay", [frame, path]) }
    @objc(gotoAndStop:path:) public func gotoAndStop(_ frame: Any, _ path: String = "") { run("gotoAndStop", [frame, path]) }
    @objc(nextFrame:) public func nextFrame(_ path: String = "") { run("nextFrame", [path]) }
    @objc(prevFrame:) public func prevFrame(_ path: String = "") { run("prevFrame", [path]) }

    // MARK: Properties, methods and events

    /// Sets properties such as x, y, alpha, rotation, scaleX, visible.
    @objc(set:properties:) public func set(_ path: String, _ properties: [String: Any]) { run("set", [path, properties]) }
    @objc(set:property:value:) public func set(_ path: String, _ property: String, _ value: Any?) { run("set", [path, property, value]) }

    @objc(get:property:completion:) public func get(_ path: String, _ property: String, _ completion: @escaping ResultHandler) {
        run("get", [path, property], completion)
    }

    /// Calls a method on an instance, e.g. `call("star", "gotoAndStop", [3])`.
    @objc(call:method:args:completion:) public func call(_ path: String, _ method: String, _ args: [Any] = [], completion: ResultHandler? = nil) {
        run("call", [path, method] + args.map { $0 as Any? }, completion)
    }

    /// Name, frame, labels, position and named children of an instance.
    @objc(info:completion:) public func info(_ path: String = "", _ completion: @escaping ResultHandler) { run("info", [path], completion) }

    /// Sends an event to the movie's own listeners (frame scripts: `movie.on(name, fn)`).
    @objc(emit:data:) public func emit(_ name: String, _ data: Any? = nil) { run("emit", [name, data]) }

    /// Listens for `movie.emit(name, data)` from frame scripts; "*" receives every event.
    @objc(on:handler:) public func on(_ name: String, _ handler: @escaping EventHandler) {
        handlers[name, default: []].append(handler)
    }

    /// Removes every handler for an event.
    @objc(off:) public func off(_ name: String) { handlers[name] = nil }

    /// Runs any bridge command (see Flanvas src/control.js).
    public func run(_ command: String, _ args: [Any?], _ completion: ResultHandler? = nil) {
        let js = FlanvasCommands.script(command, args)
        if !isReady { pending.append((js, completion)); return }
        evaluate(js, completion)
    }

    private func evaluate(_ js: String, _ completion: ResultHandler?) {
        webView.evaluateJavaScript(js) { [weak self] raw, error in
            let r = error != nil ? FlanvasCommands.Result(value: nil, error: error!.localizedDescription) : FlanvasCommands.parseResult(raw)
            if let completion = completion { completion(r.value, r.error) }
            else if let e = r.error { self?.onError?(e) }
        }
    }

    // MARK: Messages from the page

    private func applyTransparency() {
        #if canImport(UIKit)
        webView.isOpaque = !isTransparent
        webView.backgroundColor = isTransparent ? .clear : .white
        webView.scrollView.backgroundColor = webView.backgroundColor
        #else
        webView.setValue(!isTransparent, forKey: "drawsBackground")
        #endif
        if isReady && isTransparent {
            webView.evaluateJavaScript("flanvas.stage.color = null; document.body.style.background = 'transparent'; document.getElementById('stage').style.background = 'transparent';", completionHandler: nil)
        }
    }

    fileprivate func receive(_ body: Any) {
        guard let m = FlanvasCommands.parseMessage(body) else { return }
        switch m.type {
        case "ready":
            isReady = true
            applyTransparency()
            let queued = pending
            pending.removeAll()
            for (js, completion) in queued { evaluate(js, completion) }
            onReady?(m.info)
        case "event":
            guard let name = m.name else { return }
            for h in handlers[name] ?? [] { h(name, m.data) }
            for h in handlers["*"] ?? [] { h(name, m.data) }
        case "error":
            onError?(m.message ?? "error")
        default:
            break
        }
    }
}

/// WKUserContentController keeps its handlers strongly; this keeps the view from leaking.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var view: FlanvasView?
    init(_ view: FlanvasView) { self.view = view }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        view?.receive(message.body)
    }
}
