import AppKit
import CoreImage
import SwiftUI

enum DominantColorExtractor {
    static func color(from artwork: Data?) -> Color {
        guard let artwork, let image = CIImage(data: artwork) else {
            return .surfaceElevated
        }

        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else {
            return .surfaceElevated
        }

        let context = CIContext(options: [
            .workingColorSpace: NSNull(),
            .outputColorSpace: NSNull()
        ])

        guard
            let filter = CIFilter(name: "CIAreaAverage"),
            let output = {
                filter.setValue(image, forKey: kCIInputImageKey)
                filter.setValue(CIVector(cgRect: extent), forKey: kCIInputExtentKey)
                return filter.outputImage
            }(),
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        else {
            return .surfaceElevated
        }

        var rgba = [UInt8](repeating: 0, count: 4)
        context.render(
            output,
            toBitmap: &rgba,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: colorSpace
        )

        let red = Double(rgba[0]) / 255.0
        let green = Double(rgba[1]) / 255.0
        let blue = Double(rgba[2]) / 255.0
        return Color(red: red, green: green, blue: blue)
    }
}
