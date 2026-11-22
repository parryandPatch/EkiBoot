import AppKit

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write("usage: make_icon.swift <output.png>\n".data(using: .utf8)!)
    exit(1)
}

let outputPath = args[1]
let side: CGFloat = 1024
let image = NSImage(size: NSSize(width: side, height: side))
image.lockFocus()

let canvas = NSRect(x: 0, y: 0, width: side, height: side)
let rounded = NSBezierPath(roundedRect: canvas.insetBy(dx: 18, dy: 18), xRadius: 220, yRadius: 220)

if let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.18, green: 0.48, blue: 0.88, alpha: 1),
    NSColor(calibratedRed: 0.05, green: 0.16, blue: 0.40, alpha: 1)
]) {
    gradient.draw(in: rounded, angle: 90)
}

let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center

let eAttributes: [NSAttributedString.Key: Any] = [
    .font: NSFont.boldSystemFont(ofSize: 540),
    .foregroundColor: NSColor.white,
    .paragraphStyle: paragraph
]
NSAttributedString(string: "E", attributes: eAttributes)
    .draw(in: NSRect(x: 0, y: 250, width: side, height: 620))

let usbAttributes: [NSAttributedString.Key: Any] = [
    .font: NSFont.boldSystemFont(ofSize: 132),
    .foregroundColor: NSColor.white.withAlphaComponent(0.92),
    .paragraphStyle: paragraph
]
NSAttributedString(string: "USB", attributes: usbAttributes)
    .draw(in: NSRect(x: 0, y: 165, width: side, height: 170))

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write("Could not render icon.\n".data(using: .utf8)!)
    exit(1)
}

try png.write(to: URL(fileURLWithPath: outputPath))
print("Wrote \(outputPath)")
