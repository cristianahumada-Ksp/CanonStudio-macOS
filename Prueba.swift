import AppKit
@main struct Prueba {
 static func main() throws {
    let url = URL(fileURLWithPath:"Prueba-WiFi.pdf")
    var rect = CGRect(x:0,y:0,width:612,height:792)
    guard let ctx = CGContext(url as CFURL,mediaBox:&rect,nil) else {exit(1)}
    ctx.beginPDFPage(nil)
    NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:false)
    func line(_ text:String,_ y:Int,_ size:CGFloat,_ bold:Bool=false){
        (text as NSString).draw(at:NSPoint(x:54,y:y),withAttributes:[.font:bold ? NSFont.boldSystemFont(ofSize:size):NSFont.systemFont(ofSize:size),.foregroundColor:NSColor.black])
    }
    line("CANON STUDIO     /     PIXMA G3110",720,11,true)
    line("Prueba de impresión Wi-Fi",650,30,true)
    line("Papel normal · Carta · Color · 600 ppp",619,13)
    line("Comprueba que los cuatro tonos sean visibles y uniformes.",550,13)
    for (i,c) in [NSColor.black,NSColor.cyan,NSColor.magenta,NSColor.yellow].enumerated() {
        c.setFill()
        NSRect(x:54+i*126,y:510,width:112,height:17).fill()
        (["Negro","Cian","Magenta","Amarillo"][i] as NSString).draw(at:NSPoint(x:54+i*126,y:485),withAttributes:[.font:NSFont.systemFont(ofSize:11),.foregroundColor:NSColor.black])
    }
    line("Texto y líneas finas",405,15,true)
    line("ÁÉÍÓÚ  áéíóú  Ññ  ¿Qué tal se lee?  0123456789",375,11)
    for i in 0..<5 {ctx.setFillColor(gray:0,alpha:1);ctx.fill(CGRect(x:54,y:CGFloat(350-i*8),width:490,height:0.5))}
    line("Canon G3110 Wi-Fi   /   1 de 1",60,10)
    ctx.endPDFPage();ctx.closePDF()
    guard CGPDFDocument(url as CFURL)?.numberOfPages == 1 else {exit(1)}
    let p = Profile(paper:"Stationery",wireless:true)
    let args = p.arguments(url.path,copies:1)
    print(args)
    if CommandLine.arguments.contains("--send-once"){
        let s = Status.check()
        guard s.host == wifiHost && s.wifiInstalled && args[1] == wifiQueue else {exit(2)}
        let r = run("/usr/bin/lp",args)
        print(r.text)
        if !r.ok {exit(3)}
    }
 }
}
