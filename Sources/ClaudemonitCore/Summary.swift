import Foundation

/// Totals over a set of requests.
public struct Totals: Equatable, Sendable {
  public var tokens = TokenUsage()
  public var thinking = 0
  public var webSearches = 0
  public var webFetches = 0
  public var requests = 0
  public var sessions = 0
  public var cost = 0.0
  /// Requests left out of `cost` because their model has no known price.
  public var unpriced = 0

  public init(_ list: [Request] = []) {
    var ids = Set<String>()
    for request in list {
      tokens = tokens + request.tokens
      thinking += request.thinking
      webSearches += request.webSearches
      webFetches += request.webFetches
      requests += 1
      ids.insert(request.session)
      if let price = Pricing.cost(of: request) { cost += price } else { unpriced += 1 }
    }
    sessions = ids.count
  }
}

public struct Group: Equatable, Sendable, Identifiable {
  public var id: String
  public var totals: Totals
}

public enum Period: String, CaseIterable, Sendable {
  case today = "Today"
  case week = "7 days"
  case month = "30 days"
  case all = "All logs"

  public func contains(_ date: Date, now: Date, calendar: Calendar = .current) -> Bool {
    let days: Int
    switch self {
    case .today: days = 0
    case .week: days = 6
    case .month: days = 29
    case .all: return true
    }
    let today = calendar.startOfDay(for: now)
    return date >= calendar.date(byAdding: .day, value: -days, to: today) ?? today
  }
}

public struct Summary: Sendable {
  public var total: Totals
  public var models: [Group]
  public var projects: [Group]
  public var apps: [Group]
  public var machines: [Group]

  public init(
    _ requests: [Request], period: Period, now: Date, calendar: Calendar = .current
  ) {
    let included = requests.filter { period.contains($0.date, now: now, calendar: calendar) }
    func groups(by key: (Request) -> String) -> [Group] {
      Dictionary(grouping: included, by: key)
        .map { Group(id: $0.key, totals: Totals($0.value)) }
        .sorted {
          ($0.totals.cost, $0.totals.tokens.total) > ($1.totals.cost, $1.totals.tokens.total)
        }
    }
    total = Totals(included)
    models = groups { $0.model }
    projects = groups { $0.project }
    apps = groups { $0.app }
    machines = groups { $0.machine }
  }
}
