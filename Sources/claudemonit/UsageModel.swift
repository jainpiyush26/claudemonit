import ClaudemonitCore
import Foundation
import Observation

@MainActor @Observable
final class UsageModel {
  private(set) var data = UsageData()
  private(set) var updated: Date?
  private let store = UsageStore()
  private let window = PinnedWindow()

  /// The machine to also read over SSH, as typed in the settings. Empty for none.
  private(set) var remoteHost = UserDefaults.standard.string(forKey: "remoteHost") ?? ""
  private(set) var remoteFolder =
    UserDefaults.standard.string(forKey: "remoteFolder") ?? Remote.defaultFolder
  private(set) var isSyncing = false
  private(set) var syncError: String?
  private var remote: Remote? { Remote(host: remoteHost, folder: remoteFolder) }
  private let mirrors = URL.applicationSupportDirectory.appending(path: "claudemonit/remote")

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

  /// How see-through the panel and the floating window are, from 0 (solid) to `maxTransparency`.
  var transparency = min(UserDefaults.standard.double(forKey: "transparency"), maxTransparency) {
    didSet { UserDefaults.standard.set(transparency, forKey: "transparency") }
  }

  /// Keeps the windows visible enough to find the slider again.
  static let maxTransparency = 0.6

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

  /// Saves the SSH settings and reads from there straight away.
  func setRemote(host: String, folder: String) {
    remoteHost = host.trimmingCharacters(in: .whitespaces)
    remoteFolder = folder.trimmingCharacters(in: .whitespaces)
    UserDefaults.standard.set(remoteHost, forKey: "remoteHost")
    UserDefaults.standard.set(remoteFolder, forKey: "remoteFolder")
    syncError =
      remoteHost.isEmpty || remote != nil
      ? nil : "Use user@host and a folder path without spaces or symbols."
    Task { await refresh() }
  }

  func refresh() async {
    await reload()
    // One sync at a time. It can be slow, so local data is shown first.
    guard !isSyncing else { return }
    isSyncing = true
    defer { isSyncing = false }
    while let remote {
      var failure: String?
      do {
        try await remote.sync(to: remote.mirror(in: mirrors))
      } catch {
        failure = "Could not read from \(remote.host): \(error.localizedDescription)"
      }
      // Go again if the settings changed while this was running.
      if remote != self.remote { continue }
      syncError = failure
      break
    }
    removeOldMirrors()
    await reload()
  }

  private func reload() async {
    let remote = remote
    data = await store.load(remote: remote, mirror: remote?.mirror(in: mirrors))
    updated = .now
  }

  /// Deletes this app's copies of machines that are no longer set, as they hold conversations.
  private func removeOldMirrors() {
    let keep = remote?.mirror(in: mirrors).lastPathComponent
    let found = try? FileManager.default.contentsOfDirectory(atPath: mirrors.path)
    for name in found ?? [] where name != keep {
      try? FileManager.default.removeItem(at: mirrors.appending(path: name))
    }
  }
}
