// 雪の結晶のまわりを星がめぐる、宇宙のアプリアイコン (1024x1024 PNG) を描く。
// 使い方: swift Tools/make_icon.swift <出力先.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
let blue = rgb(0.40, 0.50, 0.66)

// 背景：上は白、下はほんのり青い雪の日の空
let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [rgb(1, 1, 1), rgb(0.86, 0.90, 0.96)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: size), end: .zero, options: [])

// 小さな雪の粒
var seed: UInt64 = 7
func rnd() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
}
ctx.setFillColor(rgb(0.62, 0.68, 0.78, 0.35))
for _ in 0..<30 {
    let x = rnd() * size, y = rnd() * size, r = 6 + rnd() * 10
    if hypot(x - size / 2, y - size / 2) < 560 { continue }
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

// 軌道。奥の半分は結晶のうしろ、手前の半分は前に描く
let pale = rgb(0.62, 0.70, 0.82), core = CGPoint(x: 512, y: 512), tilt: CGFloat = -0.42
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
func orbit(_ a: CGFloat, _ from: CGFloat, _ to: CGFloat, _ color: CGColor, _ w: CGFloat) {
    let p = CGMutablePath()
    for i in 0...120 {
        let t = from + (to - from) * CGFloat(i) / 120, x = cos(t) * a, y = sin(t) * a * 0.36
        let q = CGPoint(x: core.x + x * cos(tilt) - y * sin(tilt), y: core.y + x * sin(tilt) + y * cos(tilt))
        i == 0 ? p.move(to: q) : p.addLine(to: q)
    }
    ctx.addPath(p); ctx.setStrokeColor(color); ctx.setLineWidth(w); ctx.strokePath()
}
func world(_ a: CGFloat, _ t: CGFloat, _ r: CGFloat, _ fill: CGColor) {
    let x = cos(t) * a, y = sin(t) * a * 0.36, q = CGPoint(x: core.x + x * cos(tilt) - y * sin(tilt), y: core.y + x * sin(tilt) + y * cos(tilt))
    ctx.setFillColor(fill); ctx.fillEllipse(in: CGRect(x: q.x - r, y: q.y - r, width: r * 2, height: r * 2))
}
orbit(400, 0, .pi, pale, 22)
world(400, 0.75, 30, pale)

// まんなかは、雪の結晶
func point(_ d: CGFloat, _ a: CGFloat) -> CGPoint { CGPoint(x: core.x + cos(a) * d, y: core.y + sin(a) * d) }
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: rgb(0.25, 0.33, 0.48, 0.25))
ctx.setStrokeColor(blue)
let R: CGFloat = 232
ctx.setLineWidth(38)
for i in 0..<6 {
    let a = CGFloat(i) * .pi / 3 + .pi / 2
    ctx.move(to: core)
    ctx.addLine(to: point(R, a))
    for (at, len) in [(0.46, 0.24), (0.76, 0.22)] as [(CGFloat, CGFloat)] {
        let base = point(R * at, a)
        for side in [-1.0, 1.0] as [CGFloat] {
            let ba = a + side * .pi / 3
            ctx.move(to: base)
            ctx.addLine(to: CGPoint(x: base.x + cos(ba) * R * len, y: base.y + sin(ba) * R * len))
        }
    }
}
ctx.strokePath()
ctx.restoreGState()

// 手前の軌道と、灯りの色の星
orbit(400, .pi, 2 * .pi, rgb(0.93, 0.95, 0.99), 44)
orbit(400, .pi, 2 * .pi, blue, 22)
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 46, color: rgb(1, 0.72, 0.30, 0.8))
world(400, 4.05, 58, rgb(0.98, 0.72, 0.32))
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
