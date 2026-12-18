#if canImport(SwiftUI)
import SwiftUI

/// Owns a `FlanvasView` for SwiftUI, so the app can keep it and send it commands.
///
///     @StateObject private var intro = FlanvasController(resource: "intro.app")
///     var body: some View {
///         FlanvasMovie(intro)
///         Button("Again") { intro.view.gotoAndPlay("start") }
///     }
@available(iOS 14.0, macOS 12.0, *)
public final class FlanvasController: ObservableObject {
    public let view: FlanvasView
    /// The summary the movie sent when it became ready (size, frames, labels, named instances).
    @Published public private(set) var info: [String: Any]?
    /// The last event a frame script sent with movie.emit(name, data).
    @Published public private(set) var lastEvent: (name: String, data: Any?)?

    public init(view: FlanvasView = FlanvasView()) {
        self.view = view
        view.onReady = { [weak self] info in self?.info = info }
        view.on("*") { [weak self] name, data in self?.lastEvent = (name, data) }
    }

    public convenience init(resource: String, bundle: Bundle = .main, transparent: Bool = false) {
        self.init()
        view.isTransparent = transparent
        view.loadResource(resource, bundle: bundle)
    }
}

#if canImport(UIKit)
@available(iOS 14.0, *)
public struct FlanvasMovie: UIViewRepresentable {
    private let controller: FlanvasController
    public init(_ controller: FlanvasController) { self.controller = controller }
    public func makeUIView(context: Context) -> FlanvasView { controller.view }
    public func updateUIView(_ view: FlanvasView, context: Context) {}
}
#else
@available(macOS 12.0, *)
public struct FlanvasMovie: NSViewRepresentable {
    private let controller: FlanvasController
    public init(_ controller: FlanvasController) { self.controller = controller }
    public func makeNSView(context: Context) -> FlanvasView { controller.view }
    public func updateNSView(_ view: FlanvasView, context: Context) {}
}
#endif
#endif
