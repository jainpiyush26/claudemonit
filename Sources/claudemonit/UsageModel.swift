import ClaudemonitCore
import Foundation
import Observation

@MainActor @Observable
final class UsageModel {
  private(set) var data = UsageData()
  private(set) var updated: Date?
  private let store = UsageStore()
  private let window = PinnedWindow()

  /// Whether the always-on-top limits window is showing.
  var isPinned = UserDefaults.standard.bool(forKey: "pinned") {
    didSet {
      UserDefaults.standard.set(isPinned, forKey: "pinned")
      if isPinned { window.show(self) } else { window.hide() }
    }
  }

  var fontStyle =
    UserDefaults.standard.string(forKey: "fontStyle").flatMap(FontStyle.init) ?? .normal
  {
    didSet { UserDefaults.standard.set(fontStyle.rawValue, forKey: "fontStyle") }
  }

  private(set) var isRebuilding = false
  private(set) var rebuildError: String?

  /// The project folder, recorded by `scripts/install.sh`. Nil under `swift run`.
  let source = Bundle.main.object(forInfoDictionaryKey: "ClaudemonitSource") as? String

  /// Runs the installer, which replaces this app and opens the new one.
  func rebuild() {
    guard let source, !isRebuilding else { return }
    let log = URL.applicationSupportDirectory.appending(path: "claudemonit/rebuild.log")
    do {
      try Data().write(to: log)
      let output = try FileHandle(forWritingTo: log)
      let process = Process()
      process.executableURL = URL(filePath: "/bin/sh")
      process.arguments = [source + "/scripts/install.sh"]
      var environment = ProcessInfo.processInfo.environment
      environment["APP_DIR"] = Bundle.main.bundleURL.deletingLastPathComponent().path
      process.environment = environment
      // A file, not a pipe: the script outlives this app.
      process.standardOutput = output
      process.standardError = output
      // Only reached if the build fails, as success ends this app first.
      process.terminationHandler = { [weak self] process in
        let failed = process.terminationStatus != 0
        Task { @MainActor in
          self?.isRebuilding = false
          if failed { self?.rebuildError = "Rebuild failed. See \(log.path)" }
        }
      }
      rebuildError = nil
      isRebuilding = true
      try process.run()
    } catch {
      isRebuilding = false
      rebuildError = error.localizedDescription
    }
  }

  init() {
    window.onClose = { [weak self] in
      if self?.isPinned == true { self?.isPinned = false }
    }
    // Restore the window once the app has finished launching.
    Task { [weak self] in
      if let self, self.isPinned { self.window.show(self) }
    }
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
