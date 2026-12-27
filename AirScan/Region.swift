import Foundation
import ImageIO
import CoreGraphics

// AirScan expresa las coordenadas en unidades de 1/300 de pulgada desde arriba.
let params = CommandLine.arguments.dropFirst().compactMap(Int.init)
guard params.count == 6 else {exit(2)}
let dpi = params[0], inputDPI = max(150,dpi)
let gray = params[1] == 1
let data = FileHandle.standardInput.readDataToEndOfFile()
guard [75,150,300,600].contains(dpi),let src = CGImageSourceCreateWithData(data as CFData,nil),
      let raw = CGImageSourceCreateImageAtIndex(src,0,nil) else {exit(3)}
func pixels(_ n:Int,_ d:Int)->Int {Int((Double(n)*Double(d)/300).rounded())}
let w = max(1,pixels(params[4],dpi)), h = max(1,pixels(params[5],dpi))
let x = pixels(params[2],inputDPI), y = pixels(params[3],inputDPI)
let rect = CGRect(x:x,y:y,width:max(1,pixels(params[4],inputDPI)),height:max(1,pixels(params[5],inputDPI)))
guard w<=5100,h<=7016,let part = raw.cropping(to:rect),
      let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,
                          space:gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo:gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue) else {exit(4)}
ctx.interpolationQuality = .high
ctx.setFillColor(gray:1,alpha:1)
ctx.fill(CGRect(x:0,y:0,width:w,height:h))
let dh = CGFloat(h)*CGFloat(part.height)/rect.height
ctx.draw(part,in:CGRect(x:0,y:CGFloat(h)-dh,width:CGFloat(w)*CGFloat(part.width)/rect.width,height:dh))
let buffer = NSMutableData()
guard let dest = CGImageDestinationCreateWithData(buffer,"public.jpeg" as CFString,1,nil),let output = ctx.makeImage() else {exit(5)}
let opts:[CFString:Any] = [kCGImagePropertyDPIWidth:dpi,kCGImagePropertyDPIHeight:dpi,kCGImageDestinationLossyCompressionQuality:0.95]
CGImageDestinationAddImage(dest,output,opts as CFDictionary)
guard CGImageDestinationFinalize(dest) else {exit(6)}
FileHandle.standardOutput.write(buffer as Data)
