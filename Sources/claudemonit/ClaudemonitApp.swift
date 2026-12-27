import AppKit
import SwiftUI

@main
struct ClaudemonitApp: App {
  // Placeholder until log reading and usage limits are implemented.
  private let usage = 0.0

  init() {
    // Run as a menu bar app, with no Dock icon.
    NSApplication.shared.setActivationPolicy(.accessory)
  }

  var body: some Scene {
    MenuBarExtra {
      VStack(alignment: .leading, spacing: 8) {
        Text("Claude Code usage").font(.headline)
        Image(nsImage: Mascot.progressBar(usage: usage))
        Text("No usage data yet").foregroundStyle(.secondary)
        Button("Quit") { NSApplication.shared.terminate(nil) }
      }
      .padding()
    } label: {
      Image(nsImage: Mascot.menuBarIcon(usage: usage))
    }
    .menuBarExtraStyle(.window)
  }
}
