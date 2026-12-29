import Foundation

/// A machine whose Claude Code data is copied here over SSH, using `rsync`. SSH must get in
/// without asking for anything. Nothing is written on that machine.
public struct Remote: Equatable, Sendable {
  public static let defaultFolder = ".claude"

  /// `user@host`, or a host from `~/.ssh/config`.
  public let host: String
  /// Claude Code's folder there, relative to the home folder unless it starts with `/`.
  public let folder: String

  /// Returns nil if either value could be taken as an option or a shell command.
  public init?(host: String, folder: String = Remote.defaultFolder) {
    let host = host.trimmingCharacters(in: .whitespaces)
    var folder = folder.trimmingCharacters(in: .whitespaces)
    // Paths already start at the home folder, and `~` would not be expanded by every rsync.
    if folder.hasPrefix("~/") { folder.removeFirst(2) }
    while folder.count > 1, folder.hasSuffix("/") { folder.removeLast() }
    if folder.isEmpty { folder = Remote.defaultFolder }
    func isSafe(_ text: String, _ punctuation: String) -> Bool {
      !text.hasPrefix("-")
        && text.allSatisfy { $0.isLetter || $0.isNumber || punctuation.contains($0) }
    }
    guard !host.isEmpty, isSafe(host, "@._-"), isSafe(folder, "/._-") else { return nil }
    self.host = host
    self.folder = folder
  }

  /// Where this machine's copy goes, inside `root`.
  public func mirror(in root: URL) -> URL {
    root.appending(path: "\(host)_\(folder.replacingOccurrences(of: "/", with: "_"))")
  }

  public struct SyncError: LocalizedError {
    public let errorDescription: String?
  }

  /// Brings the copy in `mirror` up to date: the session logs and the status line hook's files.
  public func sync(
    to mirror: URL, ssh: String = "ssh -o BatchMode=yes -o ConnectTimeout=10"
  ) async throws {
    let logs = mirror.appending(path: "logs")
    let hook = mirror.appending(path: "hook")
    for url in [logs, hook] {
      // The logs hold conversations, so keep the copy private.
      try FileManager.default.createDirectory(
        at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
    let common = ["-rtz", "--timeout=60", "-e", ssh]
    try await rsync(
      common + [
        "--delete", "--include=*/", "--include=*.jsonl", "--exclude=*",
        "\(host):\(folder)/projects/", logs.path + "/",
      ])
    // Starting at the home folder keeps the space in "Application Support" out of the
    // remote command. The files are simply absent if the hook is not set up there.
    let support = "/Library/Application Support/claudemonit"
    try await rsync(
      common + [
        "--include=/Library/", "--include=/Library/Application Support/",
        "--include=\(support)/", "--include=\(support)/session.json",
        "--include=\(support)/limits.json", "--exclude=*",
        "\(host):./", hook.path + "/",
      ])
  }

  /// The folder of hook files within a mirror.
  static func support(in mirror: URL) -> URL {
    mirror.appending(path: "hook/Library/Application Support/claudemonit")
  }

  private func rsync(_ arguments: [String]) async throws {
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/rsync")
    process.arguments = arguments
    let errors = Pipe()
    process.standardOutput = FileHandle.nullDevice
    process.standardError = errors
    try process.run()
    // Reading to the end waits for rsync without blocking the caller's thread.
    var message: [String] = []
    for try await line in errors.fileHandleForReading.bytes.lines { message.append(line) }
    process.waitUntilExit()
    if process.terminationStatus != 0 {
      // The first line says what went wrong; the rest is rsync's own trail.
      throw SyncError(
        errorDescription: message.first ?? "rsync failed (\(process.terminationStatus))")
    }
  }
}
