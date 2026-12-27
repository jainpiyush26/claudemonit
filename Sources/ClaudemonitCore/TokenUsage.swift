/// Token counts, as reported for Claude Code requests.
public struct TokenUsage: Equatable, Sendable {
  public var input: Int
  public var output: Int
  public var cacheWrite: Int
  public var cacheRead: Int

  public init(input: Int = 0, output: Int = 0, cacheWrite: Int = 0, cacheRead: Int = 0) {
    self.input = input
    self.output = output
    self.cacheWrite = cacheWrite
    self.cacheRead = cacheRead
  }

  public var total: Int { input + output + cacheWrite + cacheRead }

  public static func + (lhs: TokenUsage, rhs: TokenUsage) -> TokenUsage {
    TokenUsage(
      input: lhs.input + rhs.input,
      output: lhs.output + rhs.output,
      cacheWrite: lhs.cacheWrite + rhs.cacheWrite,
      cacheRead: lhs.cacheRead + rhs.cacheRead)
  }
}
