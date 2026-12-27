import AppKit
import SwiftUI

/// The typeface used for the app's text.
enum FontStyle: String, CaseIterable {
  case normal = "Normal"
  case rounded = "Rounded"
  case formatted = "Formatted"

  private var design: NSFontDescriptor.SystemDesign {
    switch self {
    case .normal: .default
    case .rounded: .rounded
    case .formatted: .monospaced
    }
  }

  /// The system font at the size of `text`, in this style's design.
  // Built through AppKit because SwiftUI's `fontDesign(.rounded)` had no effect here.
  func font(_ text: NSFont.TextStyle = .body, weight: NSFont.Weight = .regular) -> Font {
    let size = NSFont.preferredFont(forTextStyle: text).pointSize
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let styled = base.fontDescriptor.withDesign(design).flatMap {
      NSFont(descriptor: $0, size: size)
    }
    return Font(styled ?? base)
  }
}

extension EnvironmentValues {
  @Entry var fontStyle = FontStyle.normal
}

extension View {
  /// Sets the style for this view and everything in it.
  func appFont(_ style: FontStyle) -> some View {
    environment(\.fontStyle, style).font(style.font())
  }
}
