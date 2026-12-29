import Foundation

/// One API request found in the session logs.
public struct Request: Equatable, Sendable {
  public var id: String
  public var date: Date
  public var model: String
  public var tokens: TokenUsage
  /// The part of `tokens.cacheWrite` written to the one-hour cache.
  public var longCacheWrite = 0
  public var thinking = 0
  public var webSearches = 0
  public var webFetches = 0
  public var isFast = false
  public var isUSOnly = false
  public var project = "unknown"
  public var session = ""
  /// Where Claude Code was running.
  public var app = "Unknown"
  /// The SSH host it ran on, or "This Mac".
  public var machine = "This Mac"

  public init(id: String, date: Date, model: String, tokens: TokenUsage) {
    self.id = id
    self.date = date
    self.model = model
    self.tokens = tokens
  }
}
