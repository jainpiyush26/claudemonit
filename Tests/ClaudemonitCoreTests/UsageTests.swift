import Foundation
import Testing

@testable import ClaudemonitCore

private let requestLine = """
  {"timestamp":"2026-01-02T03:04:05.000Z","requestId":"r1","cwd":"/tmp/demo","sessionId":"s1",\
  "message":{"id":"m1","model":"claude-sonnet-5-6","usage":{"input_tokens":1000000,\
  "output_tokens":OUTPUT,"cache_creation_input_tokens":2000000,"cache_read_input_tokens":1000000,\
  "cache_creation":{"ephemeral_1h_input_tokens":1000000}}}}
  """

private func line(output: Int) -> String {
  requestLine.replacingOccurrences(of: "OUTPUT", with: String(output))
}

private func temporaryFolder() throws -> URL {
  let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

@Test func countsARepeatedRequestOnce() async throws {
  let folder = try temporaryFolder()
  defer { try? FileManager.default.removeItem(at: folder) }
  let log = [line(output: 5), line(output: 1_000_000), "not json"].joined(separator: "\n")
  try Data(log.utf8).write(to: folder.appending(path: "a.jsonl"))
  try Data(line(output: 5).utf8).write(to: folder.appending(path: "b.jsonl"))

  let data = await UsageStore(logs: folder, support: folder, desktop: folder).load()

  #expect(data.requests.count == 1)
  #expect(data.requests.first?.tokens.output == 1_000_000)
  #expect(data.requests.first?.project == "demo")
}

@Test func pricesEachKindOfToken() throws {
  let request = try #require(LogParser.parse(Data(line(output: 1_000_000).utf8)).requests.first)
  // Input 2 + 5m write 2.5 + 1h write 4 + read 0.1 + output 10.
  let cost = try #require(Pricing.cost(of: request))
  #expect(abs(cost - 18.6) < 0.000_001)
}

@Test func leavesUnknownModelsUnpriced() {
  let request = Request(id: "a", date: .now, model: "claude-unknown", tokens: TokenUsage(input: 5))
  #expect(Pricing.cost(of: request) == nil)
  #expect(Totals([request]).unpriced == 1)
}

@Test func readsLimitsFromStatusLine() throws {
  let json = """
    {"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":2000000000}},
     "context_window":{"used_percentage":8,"context_window_size":200000}}
    """
  let snapshot = try #require(StatusSnapshot(data: Data(json.utf8), observed: .now))
  #expect(snapshot.limits.first?.id == "five_hour")
  #expect(snapshot.limits.first?.percent == 23.5)
  #expect(snapshot.contextPercent == 8)
}

@Test func readsLimitsFromUsageReportAndKeepsTheNewest() {
  let log = """
    {"timestamp":"2026-01-02T03:04:05.000Z","usageReport":{"rate_limits":{"limits":[\
    {"kind":"session","percent":4,"resets_at":"2026-01-02T08:00:00+00:00","scope":null}]}}}
    """
  let old = LogParser.parse(Data(log.utf8)).limits
  #expect(old.map(\.id) == ["five_hour"])
  #expect(old.first?.resets != nil)

  let new = Limit(id: "five_hour", percent: 50, resets: nil, observed: .now)
  #expect(Limit.latest([new] + old) == [new])
  #expect(old.first?.hasReset(at: .now) == true)
}

@Test func filtersByPeriod() {
  let now = Date(timeIntervalSince1970: 1_000_000_000)
  let requests = [0.0, 3, 20, 90].map { days in
    Request(
      id: "\(days)", date: now - days * 86_400, model: "claude-sonnet-5-6",
      tokens: TokenUsage(input: 1))
  }
  let counts = Period.allCases.map { Summary(requests, period: $0, now: now).total.requests }
  #expect(counts == [1, 2, 3, 4])
}

@Test func tellsDesktopAndTerminalRequestsApart() {
  let desktop = line(output: 1).replacingOccurrences(
    of: "\"requestId\"", with: "\"entrypoint\":\"claude-desktop\",\"requestId\"")
  let requests = LogParser.parse(Data(desktop.utf8)).requests
  #expect(requests.first?.app == "Desktop")
  #expect(Summary(requests, period: .all, now: .now).apps.map(\.id) == ["Desktop"])
}

@Test func readsDesktopSessionsAndLimits() async throws {
  let folder = try temporaryFolder()
  defer { try? FileManager.default.removeItem(at: folder) }
  let sessions = folder.appending(path: "claude-code-sessions/a/b")
  try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
  for (name, time) in [("old", 1000), ("new", 2000)] {
    let json = """
      {"cliSessionId":"\(name)","model":"claude-opus-5-6","title":"Demo","cwd":"/tmp/demo",\
      "completedTurns":3,"lastActivityAt":\(time)}
      """
    try Data(json.utf8).write(to: sessions.appending(path: "local_\(name).json"))
  }
  let history = """
    {"version":2,"samples":[{"t":2000000,"u":{"fh":7,"sd":2}},{"t":1000000,"u":{"fh":1}}]}
    """
  try Data(history.utf8).write(to: folder.appending(path: "plan-usage-history.json"))

  let data = await UsageStore(logs: folder, support: folder, desktop: folder).load()

  #expect(data.desktopSession?.id == "new")
  #expect(data.desktopSession?.project == "demo")
  #expect(data.limits.map(\.percent) == [7, 2])
}

@Test func keepsTheResetTimeOfAnOpenWindow() {
  let start = Date(timeIntervalSince1970: 1_000_000)
  let older = Limit(id: "five_hour", percent: 10, resets: start + 3600, observed: start)
  let same = Limit(id: "five_hour", percent: 20, resets: nil, observed: start + 60)
  let later = Limit(id: "five_hour", percent: 1, resets: nil, observed: start + 7200)
  #expect(Limit.latest([older, same]).first?.resets == start + 3600)
  #expect(Limit.latest([older, later]).first?.resets == nil)
  #expect(later.hasReset(at: later.observed + 5 * 3600))
  #expect(!later.hasReset(at: later.observed + 60))
}

@Test func rejectsRemoteValuesThatCouldRunSomethingElse() {
  #expect(Remote(host: "-oProxyCommand=x") == nil)
  #expect(Remote(host: "me@box; rm -rf /") == nil)
  #expect(Remote(host: "box", folder: "a b") == nil)
  #expect(Remote(host: "") == nil)
  #expect(Remote(host: " me@box.local ", folder: "~/.claude/")?.folder == ".claude")
  #expect(Remote(host: "box", folder: "")?.folder == ".claude")
}

@Test func copiesAndReadsARemoteMachine() async throws {
  let folder = try temporaryFolder()
  defer { try? FileManager.default.removeItem(at: folder) }
  let home = folder.appending(path: "home")
  let projects = home.appending(path: ".claude/projects/demo")
  let support = home.appending(path: "Library/Application Support/claudemonit")
  for url in [projects, support] {
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  }
  try Data(line(output: 7).utf8).write(to: projects.appending(path: "a.jsonl"))
  try Data("secret".utf8).write(to: projects.appending(path: "notes.txt"))
  try Data("secret".utf8).write(to: support.appending(path: "other.json"))
  let limits = #"{"rate_limits":{"five_hour":{"used_percentage":9,"resets_at":2000000000}}}"#
  for name in ["session.json", "limits.json"] {
    try Data(limits.utf8).write(to: support.appending(path: name))
  }
  // Stands in for ssh: runs the remote command in a shell here, with `home` as its home.
  let ssh = folder.appending(path: "ssh")
  let script = """
    #!/bin/sh
    while [ "$1" != rsync ]; do shift; done
    cd '\(home.path)' && exec sh -c "$*"
    """
  try Data(script.utf8).write(to: ssh)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: ssh.path)

  let remote = try #require(Remote(host: "me@box"))
  let mirror = remote.mirror(in: folder.appending(path: "mirrors"))
  try await remote.sync(to: mirror, ssh: ssh.path)

  let empty = folder.appending(path: "none")
  let store = UsageStore(logs: empty, support: empty, desktop: empty)
  let data = await store.load(remote: remote, mirror: mirror)
  #expect(data.requests.map(\.machine) == ["me@box"])
  #expect(data.session?.machine == "me@box")
  #expect(data.limits.map(\.percent) == [9])
  let copied = FileManager.default.enumerator(atPath: mirror.path)?.allObjects as? [String] ?? []
  #expect(!copied.contains { $0.hasSuffix("notes.txt") || $0.hasSuffix("other.json") })

  // A log removed there is removed from the copy.
  try FileManager.default.removeItem(at: projects.appending(path: "a.jsonl"))
  try await remote.sync(to: mirror, ssh: ssh.path)
  #expect(await store.load(remote: remote, mirror: mirror).requests.isEmpty)
}
