import Foundation

// The Claude desktop app's own files. Their format is undocumented, so anything missing or
// unexpected is skipped.

/// What the desktop app records about one of its Code sessions.
public struct DesktopSession: Equatable, Sendable {
  /// Matches `Request.session` in the session logs.
  public var id: String
  public var title: String?
  public var model: String
  public var project: String?
  public var turns: Int?
  public var lastActive: Date

  /// Returns nil for a session that has not reached a model yet.
  public init?(data: Data) {
    guard let object = (try? JSONSerialization.jsonObject(with: data)) as? JSON,
      let id = object["cliSessionId"] as? String,
      let model = object["model"] as? String,
      let milliseconds = object["lastActivityAt"] as? Double
    else { return nil }
    self.id = id
    self.model = model
    title = object["title"] as? String
    project = (object["cwd"] as? String).map { URL(fileURLWithPath: $0).lastPathComponent }
    turns = object["completedTurns"] as? Int
    lastActive = Date(timeIntervalSince1970: milliseconds / 1000)
  }
}

enum DesktopUsageHistory {
  /// The newest plan limit reading in `plan-usage-history.json`. It has no reset times.
  static func limits(_ data: Data) -> [Limit] {
    guard let object = (try? JSONSerialization.jsonObject(with: data)) as? JSON,
      let samples = object["samples"] as? [JSON],
      let newest = samples.max(by: { $0["t"] as? Double ?? 0 < $1["t"] as? Double ?? 0 }),
      let milliseconds = newest["t"] as? Double,
      let used = newest["u"] as? JSON
    else { return [] }
    let observed = Date(timeIntervalSince1970: milliseconds / 1000)
    return [("fh", "five_hour"), ("sd", "seven_day")].compactMap { key, id in
      (used[key] as? Double).map {
        Limit(id: id, percent: $0, resets: nil, observed: observed)
      }
    }
  }
}
