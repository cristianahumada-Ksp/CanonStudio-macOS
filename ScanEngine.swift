import Foundation
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

struct ScanFailure:LocalizedError {
    let errorDescription:String?
    init(_ text:String){errorDescription = text}
}
struct ScanPage:Sendable {
    let data:Data
    let dpi:Int
    let gray:Bool
    var turns = 0
    func image(preview:Bool = false)throws ->CGImage {
        guard let src = CGImageSourceCreateWithData(data as CFData,nil) else {throw ScanFailure("No se recibió una imagen válida.")}
        let full = [kCGImageSourceShouldCacheImmediately:true] as CFDictionary
        let small = [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:1100] as CFDictionary
        guard let raw = preview ? CGImageSourceCreateThumbnailAtIndex(src,0,small) : CGImageSourceCreateImageAtIndex(src,0,full) else {throw ScanFailure("No se pudo leer la imagen recibida.")}
        if turns == 0 && !gray {return raw}
        let w = turns%2 == 0 ? raw.width : raw.height
        let h = turns%2 == 0 ? raw.height : raw.width
        guard let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB(),bitmapInfo:gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue) else {throw ScanFailure("Memoria insuficiente.")}
        ctx.translateBy(x:CGFloat(w)/2,y:CGFloat(h)/2)
        ctx.rotate(by:-CGFloat(turns)*CGFloat.pi/2)
        ctx.draw(raw,in:CGRect(x: -CGFloat(raw.width)/2,y: -CGFloat(raw.height)/2,width:CGFloat(raw.width),height:CGFloat(raw.height)))
        guard let result = ctx.makeImage() else {throw ScanFailure("No se pudo girar la página.")}
        return result
    }
    static func export(_ pages:[ScanPage],type:UTType,to url:URL)throws {
        guard !pages.isEmpty else {throw ScanFailure("Faltan páginas.")}
        let bytes = NSMutableData()
        let fail = ScanFailure("No se pudo generar el archivo.")
        if type == .pdf {
            guard let consumer = CGDataConsumer(data:bytes),let pdf = CGContext(consumer:consumer,mediaBox:nil,nil) else {throw fail}
            for page in pages {
                try autoreleasepool {
                    let img = try page.image()
                    let factor = 72.0/Double(page.dpi)
                    var rect = CGRect(x:0,y:0,width:Double(img.width)*factor,height:Double(img.height)*factor)
                    let box = NSData(bytes:&rect,length:MemoryLayout<CGRect>.size)
                    pdf.beginPDFPage([kCGPDFContextMediaBox:box] as CFDictionary)
                    pdf.draw(img,in:rect)
                    pdf.endPDFPage()
                }
            }
            pdf.closePDF()
        } else {
            let page = pages[0]
            guard let dest = CGImageDestinationCreateWithData(bytes,type.identifier as CFString,1,nil) else {throw fail}
            let opts:[CFString:Any] = [kCGImagePropertyDPIWidth:page.dpi,kCGImagePropertyDPIHeight:page.dpi,kCGImageDestinationLossyCompressionQuality:0.95]
            CGImageDestinationAddImage(dest,try page.image(),opts as CFDictionary)
            guard CGImageDestinationFinalize(dest) else {throw fail}
        }
        guard bytes.length>0 else {throw fail}
        try (bytes as Data).write(to:url,options:.atomic)
    }
}

func captureScan(_ task:Process, dpi:Int,gray:Bool,letter:Bool,script:URL)throws ->ScanPage {
    let output = Pipe(), errors = Pipe()
    task.executableURL = URL(fileURLWithPath:"/usr/bin/python3")
    task.arguments = ["-IB",script.path,String(dpi),"color",letter ? "letter":"a4"]
    task.standardOutput = output
    task.standardError = errors
    try task.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    if task.terminationStatus != 0 {
        let msg = String(decoding:errors.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines)
        throw ScanFailure(msg.isEmpty ? "Captura interrumpida." : msg)
    }
    return ScanPage(data:data,dpi:dpi,gray:gray)
}
