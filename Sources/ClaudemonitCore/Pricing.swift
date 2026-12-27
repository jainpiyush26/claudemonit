/// Estimated cost at Claude API list prices, which is not what a subscription bills.
///
/// Prices are USD per million tokens, copied on 2026-12-27 from
/// https://platform.claude.com/docs/en/about-claude/pricing
public enum Pricing {
  struct Rate {
    var input, write5m, write1h, read, output: Double
  }

  private static func rate(
    _ input: Double, _ write5m: Double, _ write1h: Double, _ read: Double, _ output: Double
  ) -> Rate {
    Rate(input: input, write5m: write5m, write1h: write1h, read: read, output: output)
  }

  private static let rates: [String: Rate] = [
    "claude-fable-5-2": rate(8, 10, 16, 0.2, 40),
    "claude-fable-5-1": rate(10, 12.5, 20, 0.25, 50),
    "claude-fable-5": rate(10, 12.5, 20, 1, 50),
    "claude-opus-5-6": rate(4, 5, 8, 0.2, 20),
    "claude-opus-5-5": rate(4, 5, 8, 0.2, 20),
    "claude-opus-5": rate(5, 6.25, 10, 0.5, 25),
    "claude-opus-4-8": rate(5, 6.25, 10, 0.5, 25),
    "claude-opus-4-7": rate(5, 6.25, 10, 0.5, 25),
    "claude-opus-4-6": rate(5, 6.25, 10, 0.5, 25),
    "claude-opus-4-5": rate(5, 6.25, 10, 0.5, 25),
    "claude-sonnet-5-6": rate(2, 2.5, 4, 0.1, 10),
    "claude-sonnet-5-5": rate(2, 2.5, 4, 0.1, 10),
    "claude-sonnet-5": rate(2, 2.5, 4, 0.2, 10),
    "claude-sonnet-4-6": rate(3, 3.75, 6, 0.3, 15),
    "claude-sonnet-4-5": rate(3, 3.75, 6, 0.3, 15),
    "claude-haiku-4-5": rate(1, 1.25, 2, 0.1, 5),
  ]

  /// Fast mode input and output prices. Cache prices scale with the input price.
  private static let fast: [String: (input: Double, output: Double)] = [
    "claude-fable-5-2": (16, 80),
    "claude-opus-5-6": (8, 40),
    "claude-opus-5-5": (8, 40),
    "claude-opus-5": (10, 50),
  ]

  /// Returns nil for a model with no known price.
  public static func cost(of request: Request) -> Double? {
    let model = request.model.replacing(/-\d{8}$/, with: "")
    let tokens = request.tokens
    var price: Rate
    if model == "claude-haiku-5-5" {
      let prompt = tokens.input + tokens.cacheWrite + tokens.cacheRead
      price =
        prompt > 100_000 ? rate(0.5, 0.625, 1, 0.05, 2.5) : rate(0.1, 0.125, 0.2, 0.01, 0.5)
    } else if let known = rates[model] {
      price = known
    } else {
      return nil
    }
    if request.isFast, let premium = fast[model] {
      let scale = premium.input / price.input
      price = rate(
        premium.input, price.write5m * scale, price.write1h * scale, price.read * scale,
        premium.output)
    }

    let long = min(request.longCacheWrite, tokens.cacheWrite)
    var total = Double(tokens.input) * price.input
    total += Double(tokens.cacheWrite - long) * price.write5m
    total += Double(long) * price.write1h
    total += Double(tokens.cacheRead) * price.read
    total += Double(tokens.output) * price.output
    total /= 1_000_000
    if request.isUSOnly { total *= 1.1 }
    // Web search is billed per search: $10 per 1,000.
    return total + Double(request.webSearches) * 0.01
  }
}
