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

  /// Menu bar icon, solid white.
  static func menuBarIcon(artwork: URL = artworkURL) -> NSImage {
    let custom = NSImage(contentsOf: artwork).flatMap(whiteSilhouette)
    let size = NSSize(width: 18, height: 18)
    let image = NSImage(size: size, flipped: true) { _ in
      if let custom {
        draw(custom, in: NSRect(origin: .zero, size: size), usage: 1)
      } else {
        draw(at: NSPoint(x: 2, y: 2), pixel: 1, color: .white, usage: 1)
      }
      return true
    }
    // Template images are tinted by macOS to suit light and dark menu bars.
    return image
  }

  /// The mascot in color, in the middle of `box`. The current context must not be flipped.
  static func drawCentered(in box: NSRect, artwork: URL = artworkURL) {
    if let custom = NSImage(contentsOf: artwork) {
      let scale = min(box.width / custom.size.width, box.height / custom.size.height)
      let size = NSSize(width: custom.size.width * scale, height: custom.size.height * scale)
      custom.draw(
        in: NSRect(
          x: box.midX - size.width / 2, y: box.midY - size.height / 2,
          width: size.width, height: size.height))
    } else {
      // The owl's rows run top to bottom, so flip the context while drawing it.
      let pixel = min(box.width, box.height) / 14
      let flip = NSAffineTransform()
      flip.translateX(by: box.midX - 7 * pixel, yBy: box.midY + 7 * pixel)
      flip.scaleX(by: 1, yBy: -1)
      NSGraphicsContext.saveGraphicsState()
      flip.concat()
      draw(at: .zero, pixel: pixel, color: .systemTeal, usage: 1)
      NSGraphicsContext.restoreGraphicsState()
    }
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

  /// The image in pure white, with its near-black details (eyes, shadow) cut out.
  private static func whiteSilhouette(_ image: NSImage) -> NSImage? {
    guard let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
      let context = CGContext(
        data: nil, width: source.width, height: source.height, bitsPerComponent: 8,
        bytesPerRow: source.width * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.draw(source, in: CGRect(x: 0, y: 0, width: source.width, height: source.height))
    guard let data = context.data else { return nil }
    let bytes = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * source.height)
    for offset in stride(from: 0, to: context.bytesPerRow * source.height, by: 4) {
      var alpha = bytes[offset + 3]
      // Colors are premultiplied by alpha, so compare brightness relative to it.
      let brightest = max(bytes[offset], bytes[offset + 1], bytes[offset + 2])
      if Int(brightest) * 5 < Int(alpha) { alpha = 0 }
      for channel in 0..<4 { bytes[offset + channel] = alpha }
    }
    return context.makeImage().map { NSImage(cgImage: $0, size: image.size) }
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
