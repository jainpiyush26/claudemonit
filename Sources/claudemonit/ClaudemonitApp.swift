import AppKit
import SwiftUI

@main
struct ClaudemonitApp: App {
  @State private var model = UsageModel()

  init() {
    // Run as a menu bar app, with no Dock icon.
    NSApplication.shared.setActivationPolicy(.accessory)
  }

  var body: some Scene {
    MenuBarExtra {
      UsagePanel(model: model)
    } label: {
      Image(nsImage: Mascot.menuBarIcon(usage: model.menuBarUsage))
    }
    .menuBarExtraStyle(.window)
  }
}
