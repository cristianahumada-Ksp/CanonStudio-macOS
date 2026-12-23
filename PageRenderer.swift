import Foundation
import CoreGraphics
import ImageIO

struct PreviewError: LocalizedError {
    let errorDescription:String?
    init(_ text:String){errorDescription = text}
}

struct Sheet {
    let size:CGSize
    let printable:CGRect
    init(_ profile:Profile) throws {
        let path = "/etc/cups/ppd/"+profile.destination+".ppd"
        let text = try String(contentsOfFile:path,encoding:.isoLatin1)
        func metrics(_ name:String, _ count:Int) throws ->[CGFloat] {
            let prefix = "*"+name+" "+profile.size
            guard let line = text.components(separatedBy:"\n").first(where:{$0.hasPrefix(prefix+":") || $0.hasPrefix(prefix+"/")}),
                  let numbers = line.split(separator:"\"").dropFirst().first else {throw PreviewError("No se encontró el tamaño de papel en la cola seleccionada.")}
            let result = numbers.split(whereSeparator:{$0.isWhitespace}).compactMap{Double($0).map{CGFloat($0)}}
            guard result.count == count else {throw PreviewError("No se pudieron leer las medidas del papel.")}
            return result
        }
        let dim = try metrics("PaperDimension",2), box = try metrics("ImageableArea",4)
        size = CGSize(width:dim[0],height:dim[1])
        let area = CGRect(x:box[0],y:box[1],width:box[2]-box[0],height:box[3]-box[1])
        // Gutenprint declara la hoja completa. Reservar bordes para la alimentación.
        if profile.wifi {printable = area}
        else {
            let mm = CGFloat(72/25.4)
            let x = 7*mm, bottom = (profile.paper == "Envelope" ? 29 : 6)*mm
            printable = area.intersection(CGRect(x:x,y:bottom,width:size.width-2*x,height:size.height-bottom-8*mm))
        }
    }
}

struct Placement {
    let horizontal:Bool
    let canvas:CGSize
    let area:CGRect
    let target:CGRect
    let clipped:Bool
    let limited:Bool
    init(sheet:Sheet,source:CGSize,layout:SheetLayout) throws {
        guard source.width>0,source.height>0,layout.margins.count == 4 else {throw PreviewError("Página sin dimensiones válidas.")}
        horizontal = layout.orientation == 2 || (layout.orientation == 0 && source.width > source.height)
        let p = sheet.printable, s = sheet.size
        canvas = horizontal ? CGSize(width:s.height,height:s.width) : s
        let bounds = horizontal ? CGRect(x:p.minY,y:s.width-p.maxX,width:p.height,height:p.width) : p
        let m = layout.margins.map{CGFloat($0)*72/25.4}
        let w = canvas.width-m[1]-m[3], h = canvas.height-m[0]-m[2]
        guard min(w,h)>1 else {throw PreviewError("Reduce los márgenes para dejar espacio en la hoja.")}
        let requested = CGRect(x:m[3],y:m[2],width:w,height:h)
        area = bounds.intersection(requested)
        guard !area.isNull,min(area.width,area.height)>1 else {throw PreviewError("Los márgenes no dejan área imprimible.")}
        limited = !bounds.contains(requested)
        let scale = layout.actual ? 1 : min(area.width/source.width,area.height/source.height)*CGFloat(layout.percent)/100
        let width = source.width*scale, height = source.height*scale
        target = CGRect(x:area.midX-width/2,y:area.midY-height/2,width:width,height:height)
        clipped = width > area.width+0.01 || height > area.height+0.01
    }
}

struct PrintSource {
    let pdf:CGPDFDocument?
    let images:CGImageSource?
    let count:Int
    init(_ url:URL) throws {
        if url.pathExtension.lowercased() == "pdf", let doc = CGPDFDocument(url as CFURL) {
            guard doc.isUnlocked,doc.allowsPrinting,doc.numberOfPages>0 else {throw PreviewError("El PDF está protegido o no permite imprimir.")}
            pdf = doc; images = nil; count = doc.numberOfPages
        } else if let src = CGImageSourceCreateWithURL(url as CFURL,nil), CGImageSourceGetCount(src)>0 {
            images = src; pdf = nil; count = CGImageSourceGetCount(src)
        } else {throw PreviewError("No se pudo abrir el archivo. Elige un PDF, PNG, JPEG o TIFF válido.")}
    }
    func page(_ n:Int, context:CGContext, sheet:Sheet, layout:SheetLayout) throws -> Placement {
        let size:CGSize
        let page = pdf?.page(at:n)
        var photo:CGImage?
        if let page {
            let rect = page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))
            size = page.rotationAngle % 180 == 0 ? rect.size : CGSize(width:rect.height,height:rect.width)
        } else if let images, let attrs = CGImageSourceCopyPropertiesAtIndex(images,n-1,nil) as? [CFString:Any] {
            let maxSide = max(attrs[kCGImagePropertyPixelWidth] as? Int ?? 0, attrs[kCGImagePropertyPixelHeight] as? Int ?? 0)
            let options:[CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:maxSide]
            guard let image = CGImageSourceCreateThumbnailAtIndex(images,n-1,options as CFDictionary) else {throw PreviewError("Imagen ilegible.")}
            let dpi = (attrs[kCGImagePropertyDPIWidth] as? NSNumber)?.doubleValue ?? 72
            let factor = 72/(dpi > 0 ? dpi : 72)
            size = CGSize(width:Double(image.width)*factor,height:Double(image.height)*factor)
            photo = image
        } else {throw PreviewError("No se pudo leer la página \\(n).")}
        let pos = try Placement(sheet:sheet,source:size,layout:layout)
        context.beginPDFPage(nil)
        if pos.horizontal {
            context.translateBy(x:sheet.size.width,y:0)
            context.rotate(by:.pi/2)
        }
        context.clip(to:pos.area)
        if let page {
            context.concatenate(page.getDrawingTransform(.cropBox,rect:pos.target,rotate:0,preserveAspectRatio:true))
            context.drawPDFPage(page)
        } else if let photo {context.draw(photo,in:pos.target)}
        context.endPDFPage()
        return pos
    }
}

// Se compone cada página una sola vez. La previsualización lee el PDF listo para CUPS.
final class Prepared: @unchecked Sendable {
    let url:URL
    let positions:[Placement]
    let sheet:Sheet
    deinit {try? FileManager.default.removeItem(at:url)}
    init(file:URL,profile:Profile,layout:SheetLayout) throws {
        let source = try PrintSource(file)
        let paper = try Sheet(profile)
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("CanonStudio-"+UUID().uuidString+".pdf")
        var box = CGRect(origin:.zero,size:paper.size)
        guard let ctx = CGContext(path as CFURL,mediaBox:&box,nil) else {throw PreviewError("No se pudo crear la vista previa.")}
        var list:[Placement] = []
        do {
            defer {ctx.closePDF()}
            for i in 1...source.count {
                try Task.checkCancellation()
                let placement = try autoreleasepool {try source.page(i,context:ctx,sheet:paper,layout:layout)}
                list.append(placement)
            }
        } catch {try? FileManager.default.removeItem(at:path);throw error}
        guard CGPDFDocument(path as CFURL)?.numberOfPages == source.count else {
            try? FileManager.default.removeItem(at:path)
            throw PreviewError("No se pudo preparar el documento completo.")
        }
        url = path; positions = list; sheet = paper
    }
    func thumbnail(_ index:Int,gray:Bool)->CGImage? {
        guard positions.indices.contains(index),let doc = CGPDFDocument(url as CFURL),let page = doc.page(at:index+1) else {return nil}
        let pos = positions[index], size = pos.canvas
        let zoom = 1600/max(size.width,size.height)
        guard let ctx = CGContext(data:nil,width:Int(ceil(size.width*zoom)),height:Int(ceil(size.height*zoom)),bitsPerComponent:8,bytesPerRow:0,space:gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB(),bitmapInfo:gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue) else {return nil}
        ctx.scaleBy(x:zoom,y:zoom)
        ctx.setFillColor(gray:1,alpha:1); ctx.fill(CGRect(origin:.zero,size:size))
        if pos.horizontal {ctx.translateBy(x:0,y:size.height);ctx.rotate(by: -CGFloat.pi/2)}
        ctx.drawPDFPage(page)
        return ctx.makeImage()
    }
}
