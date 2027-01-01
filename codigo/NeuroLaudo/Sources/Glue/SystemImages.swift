//  NeuroLaudo — o que o macOS sabe ler e o NeuroLaudo não: JPEG 2000.

import Foundation
#if canImport(ImageIO)
import CoreGraphics
import ImageIO
#endif

enum SystemImages {
    /// Uma imagem JPEG 2000 em tons de cinza. O macOS a reduz a 256 tons, qualquer que seja o número de bits (visto no macOS 26).
    @Sendable static func jpeg2000(_ data: [UInt8]) -> JPEG2000.Shades? {
        #if canImport(ImageIO)
        guard let source = CGImageSourceCreateWithData(Data(data) as CFData, [kCGImageSourceTypeIdentifierHint: "public.jpeg-2000"] as CFDictionary),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary),
              image.bitsPerComponent == 8, image.bitsPerPixel == 8, let bytes = image.dataProvider?.data as Data?,
              image.width > 0, image.bytesPerRow >= image.width, bytes.count >= (image.height - 1) * image.bytesPerRow + image.width else { return nil }
        var values: [UInt8] = []
        values.reserveCapacity(image.width * image.height)
        for row in 0..<image.height {
            let start = bytes.startIndex + row * image.bytesPerRow
            values += bytes[start..<start + image.width]
        }
        return JPEG2000.Shades(rows: image.height, columns: image.width, values: values)
        #else
        return nil
        #endif
    }
}
