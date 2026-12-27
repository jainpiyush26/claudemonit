import ClaudemonitCore
import SwiftUI

/// The plan limits, each with the mascot riding its bar.
struct LimitList: View {
  let model: UsageModel
  let width: CGFloat
  @Environment(\.fontStyle) private var style

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Plan limits").font(style.font(.headline, weight: .bold))
      ForEach(model.data.limits) { limit in
        let reset = limit.hasReset(at: .now)
        VStack(alignment: .leading, spacing: 2) {
          StatRow(limit.name, reset ? "reset" : "\(Int(limit.percent.rounded()))%")
          Image(
            nsImage: Mascot.progressBar(usage: reset ? 0 : limit.percent / 100, width: width))
          SwiftUI.Group {
            if let resets = limit.resets, !reset {
              Text("Resets \(resets.formatted(.relative(presentation: .numeric)))")
            }
            Text("As of \(limit.observed.formatted(date: .abbreviated, time: .shortened))")
          }
          .font(style.font(.caption1)).foregroundStyle(.secondary)
        }
      }
      if model.data.limits.isEmpty {
        Text("No limit data yet. Send a message in Claude Code.")
          .font(style.font(.caption1)).foregroundStyle(.secondary)
      }
    }
    .frame(width: width, alignment: .leading)
  }
}

/// A label on the left and its value on the right.
struct StatRow: View {
  let label: String
  let value: String
  var note: String?
  @Environment(\.fontStyle) private var style

  init(_ label: String, _ value: String, note: String? = nil) {
    self.label = label
    self.value = value
    self.note = note
  }

  var body: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(label).lineLimit(1).truncationMode(.middle)
      Spacer()
      VStack(alignment: .trailing) {
        Text(value).monospacedDigit()
        if let note {
          Text(note).font(style.font(.caption1)).foregroundStyle(.secondary)
        }
      }
    }
  }
}
