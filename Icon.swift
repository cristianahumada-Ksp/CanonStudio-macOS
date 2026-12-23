import AppKit
let folder = URL(fileURLWithPath:CommandLine.arguments[1])
for n in [16,32,128,256,512] {
 for k in [1,2] {
 let px = n*k
 let b = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:px,pixelsHigh:px,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:b)
 NSGraphicsContext.current!.cgContext.scaleBy(x:CGFloat(px)/1024,y:CGFloat(px)/1024)
 func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ r:Int,_ color:NSColor) {
 color.setFill()
 NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:CGFloat(r),yRadius:CGFloat(r)).fill()
 }
 let dark = NSColor(red:0.04,green:0.21,blue:0.24,alpha:1)
 box(90,90,844,844,190,dark)
 box(310,550,404,230,30,.white)
 box(205,360,614,270,64,NSColor(red:0.07,green:0.60,blue:0.56,alpha:1))
 box(711,530,44,44,22,.white)
 box(279,340,466,116,30,dark)
 box(310,249,404,175,20,.white)
 for (i,c) in [dark,NSColor.systemCyan,NSColor.systemPink,NSColor.systemYellow].enumerated(){box(363+i*77,305,59,62,16,c)}
 NSGraphicsContext.current = nil
 try b.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("icon_\(n)x\(n)"+(k==2 ? "@2x":"")+".png"))
 }
}
