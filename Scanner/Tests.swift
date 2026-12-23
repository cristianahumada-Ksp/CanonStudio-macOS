import Foundation
import ImageIO
import UniformTypeIdentifiers
@main struct Tests {
 static func main() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    defer {try? FileManager.default.removeItem(at:folder)}
    let raw = try Data(contentsOf:URL(fileURLWithPath:"Studio.iconset/icon_128x128.png"))
    let page = ScanPage(data:raw,dpi:150,gray:false)
    let mono = ScanPage(data:raw,dpi:300,gray:true,turns:1)
    for type:UTType in [.png,.jpeg,.pdf] {
        let file = folder.appendingPathComponent("scan."+type.preferredFilenameExtension!)
        try ScanPage.export(type == .pdf ? [page,mono] : [mono],type:type,to:file)
        if type == .pdf {
            let pdf = CGPDFDocument(file as CFURL)!
            precondition(pdf.numberOfPages == 2)
            precondition(abs(pdf.page(at:2)!.getBoxRect(.mediaBox).width-30.72)<0.01)
        } else {
            let src = CGImageSourceCreateWithURL(file as CFURL,nil)!
            let img = CGImageSourceCreateImageAtIndex(src,0,nil)!
            precondition(img.width == 128 && img.colorSpace?.model == .monochrome)
        }
        print(type.identifier,"OK")
    }
 }
}
