import AppKit
import SwiftUI

@main
struct ClaudemonitApp: App {
  @State private var model = UsageModel()

  init() {
    // The installer runs the app this way to make its icon.
    let arguments = CommandLine.arguments
    if arguments.count == 3, arguments[1] == "--write-iconset" {
      do {
        try AppIcon.writeIconset(to: URL(filePath: arguments[2]))
        exit(0)
      } catch {
        print("Could not write the icon: \(error.localizedDescription)")
        exit(1)
      }
    }
    // Run as a menu bar app, with no Dock icon.
    NSApplication.shared.setActivationPolicy(.accessory)
  }

  var body: some Scene {
    MenuBarExtra {
      UsagePanel(model: model)
    } label: {
      Image(nsImage: Mascot.menuBarIcon())
    }
    .menuBarExtraStyle(.window)
  }
}
