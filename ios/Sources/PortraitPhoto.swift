import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum PortraitPhoto {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    /// Only sensor JPEG data enters this pipeline. It cannot access the SwiftUI
    /// viewfinder, shadows, labels, countdown or composition grid.
    static func encode(_ sensorData: Data) throws -> Data {
        guard let image = CIImage(data: sensorData, options: [.applyOrientationProperty: true]) else { throw CameraError.notReady }
        let crop = cropRect(in: image.extent)
        let upright = image.cropped(to: crop).transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        guard let cg = context.createCGImage(upright, from: upright.extent) else { throw CameraError.notReady }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { throw CameraError.notReady }
        CGImageDestinationAddImage(destination, cg, [kCGImageDestinationLossyCompressionQuality: 0.95, kCGImagePropertyOrientation: 1] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CameraError.notReady }
        return output as Data
    }
    static func cropRect(in extent: CGRect) -> CGRect {
        // Whole-pixel dimensions with an exact upright 3:4 aspect ratio.
        let unit = floor(min(extent.width / 3, extent.height / 4))
        let width = unit * 3, height = unit * 4
        return CGRect(x: floor(extent.midX-width/2), y: floor(extent.midY-height/2), width: width, height: height)
    }
}
