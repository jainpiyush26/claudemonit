import Foundation

public struct UsageData: Sendable {
  public var requests: [Request] = []
  public var limits: [Limit] = []
  public var session: StatusSnapshot?
  public var hookInstalled = false
  /// The most recently active Code session in the desktop app.
  public var desktopSession: DesktopSession?

  public init() {}
}

/// Reads session logs, the status line hook's files and the desktop app's. Never writes anything.
public actor UsageStore {
  private let logs: URL
  private let support: URL
  private let desktop: URL
  private var cache: [URL: (modified: Date, size: Int, contents: LogContents)] = [:]

  public init(
    logs: URL = .homeDirectory.appending(path: ".claude/projects"),
    support: URL = .applicationSupportDirectory.appending(path: "claudemonit"),
    desktop: URL = .applicationSupportDirectory.appending(path: "Claude")
  ) {
    self.logs = logs
    self.support = support
    self.desktop = desktop
  }

  /// `remote` and `mirror` add the data copied from another machine by `Remote.sync`.
  public func load(remote: Remote? = nil, mirror: URL? = nil) -> UsageData {
    var data = UsageData()
    var requests: [String: Request] = [:]
    var limits: [Limit] = []
    var current: [URL: (modified: Date, size: Int, contents: LogContents)] = [:]

    var sources: [(logs: URL, machine: String?)] = [(logs, nil)]
    if let remote, let mirror {
      sources.append((mirror.appending(path: "logs"), remote.host))
    }
    let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
    for source in sources {
      let files = FileManager.default.enumerator(
        at: source.logs, includingPropertiesForKeys: keys)
      while let url = files?.nextObject() as? URL {
        guard url.pathExtension == "jsonl",
          let values = try? url.resourceValues(forKeys: Set(keys)),
          let modified = values.contentModificationDate, let size = values.fileSize
        else { continue }
        var entry = cache[url]
        if entry?.modified != modified || entry?.size != size {
          guard let bytes = try? Data(contentsOf: url) else { continue }
          entry = (modified, size, LogParser.parse(bytes))
        }
        guard let entry else { continue }
        current[url] = entry
        limits += entry.contents.limits
        for var request in entry.contents.requests {
          // A request is logged several times while it streams, and again in
          // resumed sessions. Count it once, at its largest output.
          if let seen = requests[request.id], seen.tokens.output > request.tokens.output {
            continue
          }
          if let machine = source.machine { request.machine = machine }
          requests[request.id] = request
        }
      }
    }
    cache = current

    data.requests = Array(requests.values)
    var sessions = [snapshot("session.json", in: support)]
    limits += snapshot("limits.json", in: support)?.limits ?? []
    if let remote, let mirror {
      let folder = Remote.support(in: mirror)
      var session = snapshot("session.json", in: folder)
      session?.machine = remote.host
      sessions.append(session)
      limits += snapshot("limits.json", in: folder)?.limits ?? []
    }
    data.session = sessions.compactMap { $0 }.max { $0.observed < $1.observed }
    data.hookInstalled = data.session != nil
    if let bytes = try? Data(contentsOf: desktop.appending(path: "plan-usage-history.json")) {
      limits += DesktopUsageHistory.limits(bytes)
    }
    data.limits = Limit.latest(limits)
    data.desktopSession = latestDesktopSession()
    return data
  }

  private func latestDesktopSession() -> DesktopSession? {
    let folder = desktop.appending(path: "claude-code-sessions")
    let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
    var latest: DesktopSession?
    while let url = files?.nextObject() as? URL {
      guard url.lastPathComponent.hasPrefix("local_"), url.pathExtension == "json",
        let bytes = try? Data(contentsOf: url), let session = DesktopSession(data: bytes),
        session.lastActive > latest?.lastActive ?? .distantPast
      else { continue }
      latest = session
    }
    return latest
  }

  private func snapshot(_ name: String, in folder: URL) -> StatusSnapshot? {
    let url = folder.appending(path: name)
    guard let bytes = try? Data(contentsOf: url),
      let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate
    else { return nil }
    return StatusSnapshot(data: bytes, observed: modified)
  }
}
