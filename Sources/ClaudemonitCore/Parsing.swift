import Foundation

typealias JSON = [String: Any]

func parseDate(_ value: Any?) -> Date? {
  if let seconds = value as? Double { return Date(timeIntervalSince1970: seconds) }
  guard let text = value as? String else { return nil }
  let style = Date.ISO8601FormatStyle()
  return (try? style.year().month().day().time(includingFractionalSeconds: true).parse(text))
    ?? (try? Date.ISO8601FormatStyle().parse(text))
}

/// What one session log file contributes.
public struct LogContents: Sendable {
  public var requests: [Request] = []
  public var limits: [Limit] = []
}

public enum LogParser {
  public static func parse(_ data: Data) -> LogContents {
    var contents = LogContents()
    let usageMarker = Data("\"usage\"".utf8)
    let reportMarker = Data("\"usageReport\"".utf8)
    for line in data.split(separator: UInt8(ascii: "\n")) {
      // Most lines are conversation text; skip them without decoding.
      guard line.range(of: usageMarker) != nil || line.range(of: reportMarker) != nil,
        let object = (try? JSONSerialization.jsonObject(with: line)) as? JSON,
        let date = parseDate(object["timestamp"])
      else { continue }
      if let request = request(object, date: date) { contents.requests.append(request) }
      if let report = object["usageReport"] as? JSON {
        contents.limits += limits(report: report, observed: date)
      }
    }
    return contents
  }

  private static func request(_ object: JSON, date: Date) -> Request? {
    guard let message = object["message"] as? JSON,
      let usage = message["usage"] as? JSON,
      let model = message["model"] as? String, model != "<synthetic>",
      let id = message["id"] as? String ?? object["uuid"] as? String
    else { return nil }
    func count(_ key: String, in source: JSON?) -> Int { source?[key] as? Int ?? 0 }

    var request = Request(
      id: id + "/" + (object["requestId"] as? String ?? ""), date: date, model: model,
      tokens: TokenUsage(
        input: count("input_tokens", in: usage),
        output: count("output_tokens", in: usage),
        cacheWrite: count("cache_creation_input_tokens", in: usage),
        cacheRead: count("cache_read_input_tokens", in: usage)))
    request.longCacheWrite = count(
      "ephemeral_1h_input_tokens", in: usage["cache_creation"] as? JSON)
    request.thinking = count("thinking_tokens", in: usage["output_tokens_details"] as? JSON)
    let tools = usage["server_tool_use"] as? JSON
    request.webSearches = count("web_search_requests", in: tools)
    request.webFetches = count("web_fetch_requests", in: tools)
    request.isFast = usage["speed"] as? String == "fast"
    request.isUSOnly = usage["inference_geo"] as? String == "us"
    if let cwd = object["cwd"] as? String {
      request.project = URL(fileURLWithPath: cwd).lastPathComponent
    }
    request.session = object["sessionId"] as? String ?? ""
    if let entrypoint = object["entrypoint"] as? String {
      let names = ["cli": "Terminal", "claude-desktop": "Desktop", "claude-vscode": "VS Code"]
      request.app = names[entrypoint] ?? entrypoint
    }
    return request
  }

  /// Limits from the report that running `/usage` writes to the log.
  private static func limits(report: JSON, observed: Date) -> [Limit] {
    guard let rateLimits = report["rate_limits"] as? JSON else { return [] }
    var found: [Limit] = []
    for entry in rateLimits["limits"] as? [JSON] ?? [] {
      guard let kind = entry["kind"] as? String, let percent = entry["percent"] as? Double
      else { continue }
      var id = ["session": "five_hour", "weekly_all": "seven_day"][kind] ?? kind
      if let scope = entry["scope"] as? String { id += "_" + scope }
      found.append(
        Limit(
          id: id, percent: percent, resets: parseDate(entry["resets_at"]), observed: observed))
    }
    if let extra = rateLimits["extra_usage"] as? JSON, extra["is_enabled"] as? Bool == true,
      let percent = extra["utilization"] as? Double
    {
      found.append(Limit(id: "extra_usage", percent: percent, resets: nil, observed: observed))
    }
    return found
  }
}

/// The JSON Claude Code passes to the status line hook.
public struct StatusSnapshot: Sendable {
  public var observed: Date
  /// The SSH host it came from, or nil for this Mac.
  public var machine: String?
  public var limits: [Limit] = []
  public var sessionID: String?
  public var model: String?
  public var project: String?
  public var version: String?
  public var contextPercent: Double?
  public var contextSize: Int?
  public var costUSD: Double?
  public var durationMS: Double?
  public var apiDurationMS: Double?
  public var linesAdded: Int?
  public var linesRemoved: Int?

  public init?(data: Data, observed: Date) {
    guard let object = (try? JSONSerialization.jsonObject(with: data)) as? JSON else {
      return nil
    }
    self.observed = observed
    for (id, value) in object["rate_limits"] as? JSON ?? [:] {
      guard let window = value as? JSON, let percent = window["used_percentage"] as? Double
      else { continue }
      limits.append(
        Limit(
          id: id, percent: percent, resets: parseDate(window["resets_at"]), observed: observed))
    }
    sessionID = object["session_id"] as? String
    model = (object["model"] as? JSON)?["display_name"] as? String
    project = (object["cwd"] as? String).map { URL(fileURLWithPath: $0).lastPathComponent }
    version = object["version"] as? String
    let context = object["context_window"] as? JSON
    contextPercent = context?["used_percentage"] as? Double
    contextSize = context?["context_window_size"] as? Int
    let cost = object["cost"] as? JSON
    costUSD = cost?["total_cost_usd"] as? Double
    durationMS = cost?["total_duration_ms"] as? Double
    apiDurationMS = cost?["total_api_duration_ms"] as? Double
    linesAdded = cost?["total_lines_added"] as? Int
    linesRemoved = cost?["total_lines_removed"] as? Int
  }
}
