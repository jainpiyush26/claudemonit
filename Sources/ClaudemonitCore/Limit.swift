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
    resets.map { $0 <= now } ?? false
  }

  /// Keeps the most recently observed value of each limit, in display order.
  public static func latest(_ limits: [Limit]) -> [Limit] {
    let order = ["five_hour", "seven_day"]
    return Dictionary(limits.map { ($0.id, $0) }) { $0.observed >= $1.observed ? $0 : $1 }
      .values
      .sorted {
        (order.firstIndex(of: $0.id) ?? order.count, $0.id)
          < (order.firstIndex(of: $1.id) ?? order.count, $1.id)
      }
  }
}
