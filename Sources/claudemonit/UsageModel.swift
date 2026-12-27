import ClaudemonitCore
import Foundation
import Observation

@MainActor @Observable
final class UsageModel {
  private(set) var data = UsageData()
  private(set) var updated: Date?
  private let store = UsageStore()

  init() {
    Task { [weak self] in
      while let self {
        await self.refresh()
        try? await Task.sleep(for: .seconds(30))
      }
    }
  }

  func refresh() async {
    data = await store.load()
    updated = .now
  }

  /// The 5-hour limit, from 0 to 1, shown by the menu bar icon.
  var menuBarUsage: Double {
    guard let limit = data.limits.first(where: { $0.id == "five_hour" }),
      !limit.hasReset(at: .now)
    else { return 0 }
    return limit.percent / 100
  }
}
