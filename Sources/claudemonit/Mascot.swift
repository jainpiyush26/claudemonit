import AppKit

/// The app's mascot: a user-supplied image if there is one, else a pixel-art owl drawn in code.
enum Mascot {
  /// Put a PNG with a transparent background here to replace the owl.
  static let artworkURL = URL.applicationSupportDirectory
    .appending(path: "claudemonit/mascot.png")

  /// `#` is body; `.` is transparent (including the eyes).
  private static let pixels = [
    ".##........##.",
    ".###......###.",
    ".############.",
    "##############",
    "##...####...##",
    "#..#..##..#..#",
    "#..#..##..#..#",
    "##...####...##",
    "######..######",
    "##############",
    ".############.",
    "..##########..",
    "...##....##...",
    "..###....###..",
  ].map(Array.init)

  /// Menu bar icon. The owl fills from the bottom as `usage` goes from 0 to 1.
  static func menuBarIcon(usage: Double, artwork: URL = artworkURL) -> NSImage {
    let custom = NSImage(contentsOf: artwork)
    let size = NSSize(width: 18, height: 18)
    let image = NSImage(size: size, flipped: true) { _ in
      if let custom {
        draw(custom, in: NSRect(origin: .zero, size: size), usage: clamp(usage))
      } else {
        draw(at: NSPoint(x: 2, y: 2), pixel: 1, color: .black, usage: clamp(usage))
      }
      return true
    }
    // Template images are tinted by macOS to suit light and dark menu bars.
    // Supplied artwork keeps its own colors.
    image.isTemplate = custom == nil
    return image
  }

  /// Progress bar with the owl riding at the end of the filled part.
  static func progressBar(
    usage: Double, width: CGFloat = 220, artwork: URL = artworkURL
  ) -> NSImage {
    let custom = NSImage(contentsOf: artwork)
    let value = clamp(usage)
    let owl: CGFloat = 28
    let size = NSSize(width: width, height: owl + 6)
    return NSImage(size: size, flipped: true) { _ in
      let track = NSRect(x: 0, y: owl, width: width, height: 6)
      NSColor.systemGray.withAlphaComponent(0.3).setFill()
      NSBezierPath(roundedRect: track, xRadius: 3, yRadius: 3).fill()

      var filled = track
      filled.size.width = width * value
      color(for: value).setFill()
      NSBezierPath(roundedRect: filled, xRadius: 3, yRadius: 3).fill()

      let x = ((width - owl) * value).rounded()
      if let custom {
        draw(custom, in: NSRect(x: x, y: 0, width: owl, height: owl), usage: 1)
      } else {
        draw(at: NSPoint(x: x, y: 0), pixel: owl / 14, color: color(for: value), usage: 1)
      }
      return true
    }
  }

  static func clamp(_ usage: Double) -> CGFloat {
    usage.isFinite ? CGFloat(min(max(usage, 0), 1)) : 0
  }

  /// Draws the image bottom-aligned in `box`, faded above the `usage` level.
  private static func draw(_ image: NSImage, in box: NSRect, usage: CGFloat) {
    let scale = min(box.width / image.size.width, box.height / image.size.height)
    let width = image.size.width * scale
    let height = image.size.height * scale
    let target = NSRect(x: box.midX - width / 2, y: box.maxY - height, width: width, height: height)
    func paint(alpha: CGFloat) {
      image.draw(
        in: target, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true,
        hints: [.interpolation: NSImageInterpolation.none.rawValue])
    }

    var empty = target
    empty.size.height = height * (1 - usage)
    var full = target
    full.origin.y = empty.maxY
    full.size.height = height - empty.height
    for (area, alpha) in [(empty, 0.35), (full, 1.0)] where area.height > 0 {
      NSGraphicsContext.saveGraphicsState()
      area.clip()
      paint(alpha: alpha)
      NSGraphicsContext.restoreGraphicsState()
    }
  }

  private static func color(for usage: CGFloat) -> NSColor {
    if usage >= 0.9 { return .systemRed }
    if usage >= 0.7 { return .systemOrange }
    return .systemTeal
  }

  private static func draw(at origin: NSPoint, pixel: CGFloat, color: NSColor, usage: CGFloat) {
    let rows = pixels.count
    let filledRows = Int((usage * CGFloat(rows)).rounded())
    for (y, row) in pixels.enumerated() {
      let alpha: CGFloat = y >= rows - filledRows ? 1 : 0.35
      color.withAlphaComponent(alpha).setFill()
      for (x, cell) in row.enumerated() where cell == "#" {
        NSRect(
          x: origin.x + CGFloat(x) * pixel, y: origin.y + CGFloat(y) * pixel,
          width: pixel, height: pixel
        ).fill()
      }
    }
  }
}
