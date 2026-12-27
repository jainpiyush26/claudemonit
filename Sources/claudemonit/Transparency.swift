import AppKit
import SwiftUI

extension View {
  /// Makes the whole window holding this view see-through, from 0 (solid) upwards.
  func windowTransparency(_ transparency: Double) -> some View {
    background(WindowAlpha(alpha: 1 - transparency))
  }
}

/// SwiftUI's `opacity` leaves the window's own background solid, so this sets it on the window.
private struct WindowAlpha: NSViewRepresentable {
  let alpha: Double

  func makeNSView(context: Context) -> Probe { Probe() }

  func updateNSView(_ view: Probe, context: Context) {
    view.alpha = alpha
  }

  final class Probe: NSView {
    var alpha = 1.0 {
      didSet { apply() }
    }

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      guard let window else { return }
      // The menu bar window is made solid again by its closing animation.
      NotificationCenter.default.addObserver(
        self, selector: #selector(apply), name: NSWindow.didBecomeKeyNotification, object: window)
      apply()
    }

    @objc private func apply() {
      window?.alphaValue = alpha
    }
  }
}
