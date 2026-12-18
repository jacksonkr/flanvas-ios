import Foundation

/// Builds the JavaScript that `FlanvasView` runs in the page, and reads what comes back.
/// Kept free of views so it can be unit tested.
public enum FlanvasCommands {
    /// A call into the page's bridge (Flanvas src/control.js), e.g. `flanvasBridge.call("gotoAndPlay", ["intro", ""])`.
    public static func script(_ command: String, _ args: [Any?]) -> String {
        "window.flanvasBridge ? flanvasBridge.call(\(json(command)), \(json(args))) : null"
    }

    /// JSON text for a value: strings, numbers, booleans, nil, arrays and dictionaries.
    public static func json(_ value: Any?) -> String {
        let v = jsonSafe(value)
        guard let data = try? JSONSerialization.data(withJSONObject: v, options: [.fragmentsAllowed]),
              let s = String(data: data, encoding: .utf8) else { return "null" }
        return s
    }

    static func jsonSafe(_ value: Any?) -> Any {
        guard let value = value else { return NSNull() }
        if value is NSNull { return value }
        // Swift Bool, Int, Double and CGFloat all bridge to NSNumber (Bool as a JSON true/false)
        if let n = value as? NSNumber { return n }
        if let s = value as? String { return s }
        if let a = value as? [Any?] { return a.map { jsonSafe($0) } }
        if let a = value as? [Any] { return a.map { jsonSafe($0) } }
        if let d = value as? [String: Any?] { return d.mapValues { jsonSafe($0) } }
        if let d = value as? [String: Any] { return d.mapValues { jsonSafe($0) } }
        return String(describing: value)
    }

    /// The value or error of a command.
    public struct Result {
        public let value: Any?
        public let error: String?
    }

    /// The page's answer to a command: the bridge returns a JSON string, `{"ok": true, "value": ...}`
    /// or `{"ok": false, "error": "..."}`.
    public static func parseResult(_ raw: Any?) -> Result {
        guard let text = raw as? String else {
            return Result(value: nil, error: "The movie isn't loaded (no flanvasBridge in the page)")
        }
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [String: Any] else {
            return Result(value: nil, error: "Unexpected result from the page: \(text)")
        }
        if obj["ok"] as? Bool == true { return Result(value: unwrap(obj["value"]), error: nil) }
        return Result(value: nil, error: obj["error"] as? String ?? "error")
    }

    /// A message the page posts: `{"type": "ready" | "event" | "error", ...}`.
    public struct Message {
        public let type: String
        public let name: String?
        public let data: Any?
        public let info: [String: Any]?
        public let message: String?
    }

    public static func parseMessage(_ body: Any) -> Message? {
        var obj = body as? [String: Any]
        if obj == nil, let s = body as? String, let d = s.data(using: .utf8) {
            obj = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
        }
        guard let o = obj, let type = o["type"] as? String else { return nil }
        return Message(type: type, name: o["name"] as? String, data: unwrap(o["data"]),
                       info: o["info"] as? [String: Any], message: o["message"] as? String)
    }

    /// JSON null becomes nil.
    static func unwrap(_ v: Any?) -> Any? {
        if v is NSNull { return nil }
        return v
    }
}
