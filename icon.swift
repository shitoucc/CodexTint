import AppKit
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for (size, scale) in [16,32,128,256,512].flatMap({ n in [(n,1),(n,2)] }) {
    let width = size * scale
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:width, pixelsHigh:width, bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let g = context.cgContext
    g.scaleBy(x: CGFloat(width)/128, y: CGFloat(width)/128)
    NSColor(srgbRed:0.16, green:0.15, blue:0.22, alpha:1).setFill()
    NSBezierPath(roundedRect:NSRect(x:8,y:8,width:112,height:112),xRadius:26,yRadius:26).fill()
    for (y,length) in [(78,58),(61,42),(44,51)] {
        NSColor(srgbRed:0.80,green:0.74,blue:0.88,alpha:1).setFill()
        NSBezierPath(roundedRect:NSRect(x:35,y:y,width:length,height:6),xRadius:3,yRadius:3).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent("icon_\(size)x\(size)"+(scale==2 ? "@2x" : "")+".png"))
}
