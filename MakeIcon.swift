import AppKit
@main enum MakeIcon {
    static func main() throws {
        func block(_ name: String, _ data: Data) -> Data {
            let size = withUnsafeBytes(of: UInt32(data.count+8).bigEndian) { Data($0) }
            return Data(name.utf8) + size + data
        }
        var body = Data()
        for (key, n) in [("icp4",16),("icp5",32),("icp6",64),("ic07",128),("ic08",256),("ic09",512),("ic10",1024),("ic11",32),("ic12",64),("ic13",256),("ic14",512)] {
            let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            logo(CGFloat(n),inset: 0.1).draw(at: .zero, from: .zero, operation: .copy, fraction: 1)
            NSGraphicsContext.restoreGraphicsState()
            body.append(block(key, bitmap.representation(using: .png, properties: [:])!))
        }
        try block("icns", body).write(to:URL(fileURLWithPath:"NumberTyper.icns"))
    }
}
