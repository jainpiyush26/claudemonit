import Testing

@testable import ClaudemonitCore

@Test func addsEachKindOfToken() {
  let sum =
    TokenUsage(input: 1, output: 2, cacheWrite: 3, cacheRead: 4)
    + TokenUsage(input: 10, output: 20, cacheWrite: 30, cacheRead: 40)

  #expect(sum == TokenUsage(input: 11, output: 22, cacheWrite: 33, cacheRead: 44))
  #expect(sum.total == 110)
}
