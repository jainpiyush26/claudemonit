import Foundation

/// How much of one plan limit is used, as of `observed`.
public struct Limit: Equatable, Sendable, Identifiable {
  public var id: String
  public var percent: Double
  public var resets: Date?
  public var observed: Date

  public var name: String {
    switch id {
    case "five_hour": "5-hour limit"
    case "seven_day": "Weekly limit"
    case "spend_limit": "Spend limit"
    case "extra_usage": "Extra usage"
    default: id.replacingOccurrences(of: "_", with: " ").capitalized
    }
  }

  /// True once the window has reset, which makes `percent` out of date.
  public func hasReset(at now: Date) -> Bool {
    if let resets { return resets <= now }
    // With no reset time, a reading is stale once a whole window has passed.
    let windows: [String: TimeInterval] = ["five_hour": 5 * 3600, "seven_day": 7 * 86_400]
    return windows[id].map { now.timeIntervalSince(observed) >= $0 } ?? false
  }

  /// Keeps the most recently observed value of each limit, in display order.
  public static func latest(_ limits: [Limit]) -> [Limit] {
    let order = ["five_hour", "seven_day"]
    return Dictionary(grouping: limits, by: \.id)
      .values
      .compactMap { readings in
        guard var newest = readings.max(by: { $0.observed < $1.observed }) else { return nil }
        // Some sources give no reset time. Borrow one from an older reading, as long as
        // that window was still open when the newest reading was taken.
        if newest.resets == nil {
          newest.resets = readings.compactMap(\.resets).filter { $0 > newest.observed }.max()
        }
        return newest
      }
      .sorted {
        (order.firstIndex(of: $0.id) ?? order.count, $0.id)
          < (order.firstIndex(of: $1.id) ?? order.count, $1.id)
      }
  }
}
