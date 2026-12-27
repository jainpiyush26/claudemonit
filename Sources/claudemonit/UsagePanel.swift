import AppKit
import ClaudemonitCore
import SwiftUI

struct UsagePanel: View {
  let model: UsageModel
  @State private var period = Period.today

  private let width: CGFloat = 320

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          limits
          Divider()
          usage
          session
        }
        .frame(width: width, alignment: .leading)
      }
      .frame(height: 520)
      Divider()
      HStack {
        if let updated = model.updated {
          Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
            .font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Button("Refresh") { Task { await model.refresh() } }
        Button("Quit") { NSApplication.shared.terminate(nil) }
      }
      .frame(width: width)
    }
    .padding()
  }

  @ViewBuilder private var limits: some View {
    Text("Plan limits").font(.headline)
    ForEach(model.data.limits) { limit in
      let reset = limit.hasReset(at: .now)
      VStack(alignment: .leading, spacing: 2) {
        row(limit.name, reset ? "reset" : "\(Int(limit.percent.rounded()))%")
        Image(nsImage: Mascot.progressBar(usage: reset ? 0 : limit.percent / 100, width: width))
        Group {
          if let resets = limit.resets, !reset {
            Text("Resets \(resets.formatted(.relative(presentation: .numeric)))")
          }
          Text("As of \(limit.observed.formatted(date: .abbreviated, time: .shortened))")
        }
        .font(.caption).foregroundStyle(.secondary)
      }
    }
    if model.data.limits.isEmpty {
      Text("No limit data yet").foregroundStyle(.secondary)
    }
    if !model.data.hookInstalled {
      Text("No status line data yet. Send a message in Claude Code.")
        .font(.caption).foregroundStyle(.secondary)
    }
  }

  @ViewBuilder private var usage: some View {
    let summary = Summary(model.data.requests, period: period, now: .now)
    let total = summary.total
    Picker("Period", selection: $period) {
      ForEach(Period.allCases, id: \.self) { Text($0.rawValue) }
    }
    .pickerStyle(.segmented)
    .labelsHidden()

    row("Estimated cost", money(total.cost)).font(.headline)
    Text(
      total.unpriced == 0
        ? "At API list prices, not your subscription bill"
        : "At API list prices; \(total.unpriced) requests have no known price"
    )
    .font(.caption).foregroundStyle(.secondary)
    row("Total tokens", count(total.tokens.total))
    row("Input", count(total.tokens.input))
    row("Output", count(total.tokens.output))
    row("of which thinking", count(total.thinking))
    row("Cache write", count(total.tokens.cacheWrite))
    row("Cache read", count(total.tokens.cacheRead))
    row("Requests", total.requests.formatted())
    row("Sessions", total.sessions.formatted())
    row("Web searches / fetches", "\(total.webSearches) / \(total.webFetches)")
    groups("By model", summary.models)
    groups("By project", summary.projects)
  }

  @ViewBuilder private var session: some View {
    if let session = model.data.session {
      Divider()
      Text("Latest session").font(.headline)
      if let project = session.project { row("Project", project) }
      if let name = session.model { row("Model", name) }
      if let percent = session.contextPercent {
        let size = session.contextSize.map { " of \(count($0))" } ?? ""
        row("Context used", "\(Int(percent.rounded()))%\(size)")
      }
      if let cost = session.costUSD { row("Cost", money(cost)) }
      if let duration = session.durationMS { row("Duration", time(duration)) }
      if let duration = session.apiDurationMS { row("API time", time(duration)) }
      if let added = session.linesAdded, let removed = session.linesRemoved {
        row("Lines added / removed", "\(added) / \(removed)")
      }
      if let version = session.version { row("Claude Code", version) }
    }
  }

  @ViewBuilder private func groups(_ title: String, _ list: [ClaudemonitCore.Group]) -> some View {
    if !list.isEmpty {
      Text(title).font(.subheadline.bold()).padding(.top, 4)
      ForEach(list) { group in
        row(group.id, "\(count(group.totals.tokens.total)) · \(money(group.totals.cost))")
      }
    }
  }

  private func row(_ label: String, _ value: String) -> some View {
    HStack {
      Text(label).lineLimit(1).truncationMode(.middle)
      Spacer()
      Text(value).monospacedDigit()
    }
  }

  private func count(_ number: Int) -> String {
    number.formatted(.number.notation(.compactName))
  }

  private func money(_ amount: Double) -> String {
    amount.formatted(.currency(code: "USD"))
  }

  private func time(_ milliseconds: Double) -> String {
    Duration.seconds(milliseconds / 1000).formatted(.units(allowed: [.hours, .minutes, .seconds]))
  }
}
