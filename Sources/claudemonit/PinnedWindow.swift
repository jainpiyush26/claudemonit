import AppKit
import SwiftUI

/// A small window with the plan limits that stays above other apps.
@MainActor
final class PinnedWindow: NSObject, NSWindowDelegate {
  private var panel: NSPanel?
  var onClose: () -> Void = {}

  func show(_ model: UsageModel) {
    guard panel == nil else { return }
    let panel = NSPanel(
      contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel, .utilityWindow],
      backing: .buffered, defer: false)
    panel.title = "claudemonit"
    panel.level = .floating
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let content = NSHostingController(
      rootView: PinnedLimits(model: model))
    content.sizingOptions = .preferredContentSize
    panel.contentViewController = content
    panel.delegate = self
    // Remembers where the window was dragged to.
    if !panel.setFrameUsingName("pinned") { panel.center() }
    panel.setFrameAutosaveName("pinned")
    // This window can't be minimized or zoomed, so drop those greyed-out buttons.
    panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
    panel.standardWindowButton(.zoomButton)?.isHidden = true
    // The close button only shows while the pointer is over the window. The tracking area
    // is on the frame view, so that it covers the title bar holding the button.
    panel.standardWindowButton(.closeButton)?.isHidden = true
    if let frameView = panel.contentView?.superview {
      frameView.addTrackingArea(
        NSTrackingArea(
          rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
          owner: self))
    }
    panel.orderFrontRegardless()
    self.panel = panel
  }

  @objc func mouseEntered(with event: NSEvent) {
    panel?.standardWindowButton(.closeButton)?.isHidden = false
  }

  @objc func mouseExited(with event: NSEvent) {
    panel?.standardWindowButton(.closeButton)?.isHidden = true
  }

  func hide() {
    panel?.close()
  }

  func windowWillClose(_ notification: Notification) {
    panel = nil
    onClose()
  }
}

private struct PinnedLimits: View {
  let model: UsageModel

  var body: some View {
    LimitList(model: model, width: 220).padding(12).appFont(model.fontStyle)
      .windowTransparency(model.transparency)
  }
}
