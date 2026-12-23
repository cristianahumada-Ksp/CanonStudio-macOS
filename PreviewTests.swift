import Foundation
import CoreGraphics
import ImageIO

@main struct PreviewTests {
    static func main() throws {
        let test = URL(fileURLWithPath:"Prueba-WiFi.pdf")
        let photo = URL(fileURLWithPath:"Studio.iconset/icon_128x128.png")
        let wifi = Profile(paper:"Stationery",wireless:true)
        let usb = Profile()
        for p in [wifi,usb] {
            for size in p.sizeOptions.keys {
                var option = p; option.size = size
                let paper = try Sheet(option)
                precondition(paper.printable.width>0)
                let pos = try Placement(sheet:paper,source:CGSize(width:200,height:450),layout:SheetLayout())
                precondition(!pos.clipped)
            }
            let doc = try Prepared(file:test,profile:p,layout:SheetLayout())
            precondition(doc.positions.count == 1 && !doc.positions[0].horizontal)
            precondition(doc.thumbnail(0,gray:true) != nil)
            let args = p.arguments(doc.url.path,copies:1,prepared:true)
            precondition(!args.contains("fit-to-page") && args.contains("print-scaling=none"))
        }
        var set = SheetLayout(orientation:2,margins:[10,15,20,25],linked:false,percent:75)
        let landscape = try Prepared(file:test,profile:wifi,layout:set)
        let pos = landscape.positions[0]
        precondition(pos.horizontal && !pos.clipped && abs(pos.area.minX-25*72/25.4)<0.1)
        precondition(abs(pos.target.height-pos.area.height*0.75)<0.01)
        if CommandLine.arguments.contains("--sample") {
            let url = URL(fileURLWithPath:"/private/tmp/CanonPreviewTest.png")
            let dest = CGImageDestinationCreateWithURL(url as CFURL,"public.png" as CFString,1,nil)!
            CGImageDestinationAddImage(dest,landscape.thumbnail(0,gray:false)!,nil)
            CGImageDestinationFinalize(dest)
            try Data(contentsOf:landscape.url).write(to:URL(fileURLWithPath:"/private/tmp/CanonPreviewTest.pdf"))
        }
        set.percent = 150
        let cropped = try Prepared(file:photo,profile:wifi,layout:set)
        precondition(cropped.positions[0].clipped)
        set.actual = true
        let actual = try Prepared(file:test,profile:wifi,layout:set)
        precondition(actual.positions[0].clipped && actual.positions[0].target.width == 612)
        let multi = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".pdf")
        defer {try? FileManager.default.removeItem(at:multi)}
        var rect = CGRect(x:0,y:0,width:400,height:200)
        let ctx = CGContext(multi as CFURL,mediaBox:&rect,nil)!
        for _ in 1...2 {ctx.beginPDFPage(nil);ctx.fill(rect);ctx.endPDFPage()}
        ctx.closePDF()
        let doc = try Prepared(file:multi,profile:wifi,layout:SheetLayout())
        precondition(doc.positions.count == 2 && doc.positions[1].horizontal && doc.thumbnail(1,gray:false) != nil)
        var profile = wifi;profile.layout = set
        let saved = try JSONDecoder().decode(Profile.self,from:JSONEncoder().encode(profile))
        precondition(saved == profile)
        print("OK · 23 tamaños, PDF, PNG, varias páginas, orientación, recorte, escala, márgenes, perfiles, USB y Wi-Fi")
    }
}
