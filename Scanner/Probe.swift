import Foundation
import ImageIO
let data = FileHandle.standardInput.readDataToEndOfFile()
if let source = CGImageSourceCreateWithData(data as CFData,nil), let image = CGImageSourceCreateImageAtIndex(source,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary) {
 print(CGImageSourceGetType(source)!,image.width,image.height, image.bitsPerPixel,CGImageSourceGetStatusAtIndex(source,0).rawValue)
} else {print("No se recibió una imagen válida"); exit(1)}
