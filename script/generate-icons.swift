#!/usr/bin/env swift
//
//  generate-icons.swift
//  MWM
//
//  Draws MWM's icons, so they can be changed and regenerated instead of
//  edited as binary files:
//
//    swift script/generate-icons.swift MWM/Resources
//    swift script/generate-icons.swift MWM/Resources --preview /tmp/mwm-preview
//
//  Writes icon.icns (the app icon), status.pdf and statusActive.pdf (the menu
//  bar symbol, as template images). With --preview it also writes PNGs to look at.
//
import AppKit

// MARK: - Helpers

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(colorSpace: sRGB, components: [
    CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, alpha,
  ])!
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
  CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func bitmap(pixels: Int, draw: (CGContext) -> Void) -> NSBitmapImageRep {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                             bytesPerRow: 0, bitsPerPixel: 0)!
  let graphics = NSGraphicsContext(bitmapImageRep: rep)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = graphics
  draw(graphics.cgContext)
  NSGraphicsContext.restoreGraphicsState()
  return rep
}

func writePNG(_ rep: NSBitmapImageRep, to url: URL) {
  try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

// MARK: - App icon

// Four glass windows tiled in a zigzag on indigo; the top right one is solid white.

private let indigo: UInt32 = 0x5548E8
private let indigoDeep: UInt32 = 0x170F4A
private let glow: UInt32 = 0x9B7BFF

private func gradient(_ stops: [(CGColor, CGFloat)]) -> CGGradient {
  CGGradient(colorsSpace: sRGB, colors: stops.map { $0.0 } as CFArray, locations: stops.map { $0.1 })!
}

private func fill(_ ctx: CGContext, _ path: CGPath, with stops: [(CGColor, CGFloat)], from: CGPoint, to: CGPoint) {
  ctx.saveGState()
  ctx.addPath(path)
  ctx.clip()
  ctx.drawLinearGradient(gradient(stops), start: from, end: to,
                         options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
  ctx.restoreGState()
}

// Drawn on a 1024 x 1024 canvas, on Apple's icon grid: an 824-point body with a 100-point margin.
func drawAppIcon(_ ctx: CGContext, scale s: CGFloat) {
  ctx.saveGState()
  ctx.scaleBy(x: s, y: s)

  // The design is laid out on a 100 x 100 square with the origin at the top left.
  let unit: CGFloat = 8.24
  func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: 100 + x * unit, y: 100 + (100 - y - h) * unit, width: w * unit, height: h * unit)
  }

  let body = box(0, 0, 100, 100)
  let shape = roundedRect(body, 185)
  fill(ctx, shape, with: [(color(indigo), 0), (color(indigoDeep), 1)],
       from: CGPoint(x: body.minX, y: body.maxY), to: CGPoint(x: body.maxX, y: body.minY))

  // A soft light coming from below.
  ctx.saveGState()
  ctx.addPath(shape)
  ctx.clip()
  ctx.translateBy(x: body.midX, y: body.minY + 22 * unit)
  ctx.scaleBy(x: 1.35, y: 1)
  ctx.drawRadialGradient(gradient([(color(glow, 0.55), 0), (color(glow, 0), 1)]), startCenter: .zero, startRadius: 0,
                         endCenter: .zero, endRadius: 40 * unit, options: [])
  ctx.restoreGState()

  let panes: [(rect: CGRect, tint: CGFloat, buttons: Bool, solid: Bool)] = [
    (box(13, 13, 35, 27), 0.14, false, false),
    (box(13, 44, 35, 43), 0.28, false, false),
    (box(52, 13, 35, 43), 1, true, true),
    (box(52, 60, 35, 27), 0.14, false, false),
  ]
  for pane in panes {
    let path = roundedRect(pane.rect, 8 * unit)
    let top = CGPoint(x: pane.rect.minX, y: pane.rect.maxY)
    let opposite = CGPoint(x: pane.rect.maxX, y: pane.rect.minY)

    // The shadow, drawn outside the pane only so the glass stays clear. Shadows ignore the scale, so it's applied here.
    ctx.saveGState()
    ctx.addRect(body.insetBy(dx: -100, dy: -100))
    ctx.addPath(path)
    ctx.clip(using: .evenOdd)
    ctx.setShadow(offset: CGSize(width: 0, height: -3 * unit * s), blur: 6 * unit * s, color: color(0x02030F, 0.4))
    ctx.addPath(path)
    ctx.setFillColor(color(0x000000))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.addPath(path)
    ctx.setFillColor(color(0xFFFFFF, pane.tint))
    ctx.fillPath()

    if !pane.solid {
      fill(ctx, path, with: [(color(0xFFFFFF, 0.25), 0), (color(0xFFFFFF, 0), 0.5), (color(0xFFFFFF, 0.08), 1)],
           from: top, to: opposite)
      // A bright rim, strongest along the top edge.
      let rim = path.copy(strokingWithWidth: 0.9 * unit, lineCap: .butt, lineJoin: .round, miterLimit: 10)
      ctx.saveGState()
      ctx.addPath(path)
      ctx.clip()
      fill(ctx, rim, with: [(color(0xFFFFFF, 1), 0), (color(0xFFFFFF, 0.22), 0.5), (color(0xFFFFFF, 0.5), 1)],
           from: CGPoint(x: pane.rect.midX, y: pane.rect.maxY), to: CGPoint(x: pane.rect.midX, y: pane.rect.minY))
      ctx.restoreGState()
    }

    // Window buttons, without the macOS colors.
    for i in 0..<(pane.buttons ? 3 : 0) {
      let center = CGPoint(x: pane.rect.minX + (6.5 + CGFloat(i) * 5.4) * unit, y: pane.rect.maxY - 6.5 * unit)
      let radius = 1.9 * unit
      ctx.setFillColor(color(indigo))
      ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
  }

  ctx.addPath(roundedRect(body.insetBy(dx: 4, dy: 4), 181))
  ctx.setStrokeColor(color(0xFFFFFF, 0.28))
  ctx.setLineWidth(8)
  ctx.strokePath()

  ctx.restoreGState()
}

func writeAppIcon(to resources: URL, preview: URL?) {
  let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("MWM-\(UUID().uuidString).iconset")
  try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
  let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
  ]
  for (name, pixels) in sizes {
    let rep = bitmap(pixels: pixels) { drawAppIcon($0, scale: CGFloat(pixels) / 1024) }
    writePNG(rep, to: iconset.appendingPathComponent("\(name).png"))
  }
  let task = Process()
  task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
  task.arguments = ["-c", "icns", iconset.path, "-o", resources.appendingPathComponent("icon.icns").path]
  try! task.run()
  task.waitUntilExit()
  precondition(task.terminationStatus == 0, "iconutil failed")
  try? FileManager.default.removeItem(at: iconset)

  if let preview {
    writePNG(bitmap(pixels: 512) { drawAppIcon($0, scale: 0.5) }, to: preview.appendingPathComponent("icon-512.png"))
    writePNG(bitmap(pixels: 32) { drawAppIcon($0, scale: 32.0 / 1024) }, to: preview.appendingPathComponent("icon-32.png"))
  }
}

// MARK: - Menu bar symbol

// Drawn on an 18 x 18 point canvas as a template image: only the shape matters,
// and macOS colors it for light and dark menu bars.
func drawStatusSymbol(_ ctx: CGContext, active: Bool,
                      ink: CGColor = CGColor(colorSpace: CGColorSpaceCreateDeviceGray(), components: [0, 1])!) {
  ctx.setFillColor(ink)
  ctx.setStrokeColor(ink)
  ctx.setLineWidth(1.2)

  // The app icon's four windows. Active fills the one that's white in the icon.
  let windows: [(CGRect, Bool)] = [
    (CGRect(x: 2, y: 11, width: 6.4, height: 5), false),
    (CGRect(x: 2, y: 2, width: 6.4, height: 7.8), false),
    (CGRect(x: 9.6, y: 8.2, width: 6.4, height: 7.8), active),
    (CGRect(x: 9.6, y: 2, width: 6.4, height: 5), false),
  ]
  for (rect, filled) in windows {
    if filled {
      ctx.addPath(roundedRect(rect, 1.8))
      ctx.fillPath()
    } else {
      ctx.addPath(roundedRect(rect.insetBy(dx: 0.6, dy: 0.6), 1.3))
      ctx.strokePath()
    }
  }
}

func writeStatusPDF(to url: URL, active: Bool) {
  var box = CGRect(x: 0, y: 0, width: 18, height: 18)
  let ctx = CGContext(url as CFURL, mediaBox: &box, nil)!
  ctx.beginPDFPage(nil)
  drawStatusSymbol(ctx, active: active)
  ctx.endPDFPage()
  ctx.closePDF()
}

// One image with everything: the icon at a few sizes, and the menu bar symbol
// in a light and a dark menu bar, resting and active.
func writePreviewSheet(to url: URL) {
  let width = 1240, height = 760
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                             bytesPerRow: 0, bitsPerPixel: 0)!
  let graphics = NSGraphicsContext(bitmapImageRep: rep)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = graphics
  let ctx = graphics.cgContext

  func icon(at origin: CGPoint, size: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: origin.x, y: origin.y)
    drawAppIcon(ctx, scale: size / 1024)
    ctx.restoreGState()
  }
  func menuBar(y: CGFloat, dark: Bool) {
    let background = dark ? color(0x1E1E20) : color(0xE8E8EA)
    ctx.setFillColor(background)
    ctx.fill(CGRect(x: 40, y: y, width: 540, height: 52))
    let ink = dark ? color(0xFFFFFF) : color(0x000000)
    for (i, active) in [false, true].enumerated() {
      ctx.saveGState()
      ctx.translateBy(x: 70 + CGFloat(i) * 90, y: y + 8)
      ctx.scaleBy(x: 2, y: 2)
      drawStatusSymbol(ctx, active: active, ink: ink)
      ctx.restoreGState()
    }
  }

  ctx.setFillColor(color(0xF4F4F6))
  ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
  ctx.setFillColor(color(0x17171A))
  ctx.fill(CGRect(x: 620, y: 0, width: 620, height: 380))

  icon(at: CGPoint(x: -20, y: 260), size: 520)
  icon(at: CGPoint(x: 600, y: 450), size: 256)
  icon(at: CGPoint(x: 880, y: 450), size: 128)
  icon(at: CGPoint(x: 1040, y: 450), size: 64)
  icon(at: CGPoint(x: 1140, y: 450), size: 32)
  icon(at: CGPoint(x: 600, y: 60), size: 256)
  icon(at: CGPoint(x: 880, y: 60), size: 128)
  icon(at: CGPoint(x: 1040, y: 60), size: 64)
  icon(at: CGPoint(x: 1140, y: 60), size: 32)

  menuBar(y: 180, dark: false)
  menuBar(y: 100, dark: true)
  NSGraphicsContext.restoreGraphicsState()
  writePNG(rep, to: url)
}

// MARK: - Main

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
  print("usage: generate-icons.swift <resources directory> [--preview <directory>]")
  exit(1)
}
let resources = URL(fileURLWithPath: arguments[1])
var preview: URL?
if let flag = arguments.firstIndex(of: "--preview"), flag + 1 < arguments.count {
  preview = URL(fileURLWithPath: arguments[flag + 1])
  try! FileManager.default.createDirectory(at: preview!, withIntermediateDirectories: true)
}

writeAppIcon(to: resources, preview: preview)
writeStatusPDF(to: resources.appendingPathComponent("status.pdf"), active: false)
writeStatusPDF(to: resources.appendingPathComponent("statusActive.pdf"), active: true)
if let preview { writePreviewSheet(to: preview.appendingPathComponent("preview-sheet.png")) }
print("Wrote icon.icns, status.pdf and statusActive.pdf to \(resources.path)")
