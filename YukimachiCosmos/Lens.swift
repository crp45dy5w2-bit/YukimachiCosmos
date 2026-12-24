import AppKit
import MetalKit

/// 望遠鏡のレンズ。章ごとの背景と粒を描き、光をにじませて仕上げる（GPU）
final class Lens {
    static let shared = Lens()
    struct Uniforms {
        var cam = SIMD4<Float>.zero    // 中心 x, y と、1 単位の長さ（画面の -1...1 で）
        var misc = SIMD4<Float>.zero   // 時刻, 1 単位のピクセル数, 章, 濃さ
        var back = SIMD4<Float>.zero, size = SIMD4<Float>.zero
    }
    struct Layer { var u: Uniforms, list: [Drawing.Inst], world: World? = nil }

    let device: MTLDevice, queue: MTLCommandQueue
    private let back, sprite, last: MTLRenderPipelineState
    private let glyphs: MTLTexture
    private var film: MTLTexture?

    private init() {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else { fatalError("この Mac では Metal が使えません") }
        device = d; queue = q
        do {
            let lib = try d.makeLibrary(source: Shader.source, options: nil)
            func pipe(_ v: String, _ f: String, _ format: MTLPixelFormat, _ over: MTLBlendFactor?) throws -> MTLRenderPipelineState {
                let p = MTLRenderPipelineDescriptor()
                p.vertexFunction = lib.makeFunction(name: v); p.fragmentFunction = lib.makeFunction(name: f)
                let c = p.colorAttachments[0]!
                c.pixelFormat = format
                if let over { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.destinationRGBBlendFactor = over; c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = over }
                return try d.makeRenderPipelineState(descriptor: p)
            }
            back = try pipe("full", "backFrag", .rgba16Float, .one)
            sprite = try pipe("spriteVert", "spriteFrag", .rgba16Float, .oneMinusSourceAlpha)
            last = try pipe("full", "finish", .bgra8Unorm, nil)
        } catch { fatalError("レンズの準備に失敗: \(error)") }
        glyphs = Self.letters(d)
    }

    /// 元素と素粒子の記号を、よこ 16 ずつの升目に焼いておく。並べ方は Shader.swift とそろえる
    private static func letters(_ d: MTLDevice) -> MTLTexture {
        let s = 96, rows = 9, w = 16 * s, h = rows * s
        precondition(El.allCases.count <= 16 * rows)
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        for (i, e) in El.allCases.enumerated() {
            let l = CTLineCreateWithAttributedString(NSAttributedString(string: e.symbol, attributes: [.font: NSFont.systemFont(ofSize: 58, weight: .semibold), .foregroundColor: NSColor.white])), b = CTLineGetBoundsWithOptions(l, .useOpticalBounds)
            c.textPosition = CGPoint(x: CGFloat(i % 16 * s) + (CGFloat(s) - b.width) / 2, y: CGFloat((rows - 1 - i / 16) * s + 28))
            CTLineDraw(l, c)
        }
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
        let tex = d.makeTexture(descriptor: t)!
        tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: c.data!, bytesPerRow: w)
        return tex
    }

    /// 地形を絵にする。赤が高さ、緑がしめりけ、青が川
    private func ground(_ w: World) -> MTLTexture {
        if let t = w.picture as? MTLTexture { return t }
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Unorm, width: World.nx, height: World.ny, mipmapped: false), tex = device.makeTexture(descriptor: t)!
        func u(_ x: Float) -> UInt16 { UInt16(max(0, min(1, x)) * 65535) }
        let px = w.high.indices.map { SIMD4<UInt16>(u(w.high[$0]), u(w.wet[$0]), u(w.river[$0]), 65535) }
        px.withUnsafeBytes { tex.replace(region: MTLRegionMake2D(0, 0, World.nx, World.ny), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: World.nx * 8) }
        w.picture = tex
        return tex
    }

    func render(_ buf: MTLCommandBuffer, _ layers: [Layer], to out: MTLTexture, thermal: Bool, floor: Double, noise: Double) {
        let w = out.width, h = out.height
        if film?.width != w || film?.height != h {
            let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: w, height: h, mipmapped: true)
            t.usage = [.renderTarget, .shaderRead]; t.storageMode = .private
            film = device.makeTexture(descriptor: t)
        }
        guard let film else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = film; pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let e = buf.makeRenderCommandEncoder(descriptor: pass) else { return }
        for l in layers {
            var u = l.u
            e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0); e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
            e.setFragmentTexture(l.world.map(ground) ?? glyphs, index: 0)
            e.setRenderPipelineState(back); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            guard !l.list.isEmpty, let b = device.makeBuffer(bytes: l.list, length: l.list.count * MemoryLayout<Drawing.Inst>.stride) else { continue }
            e.setRenderPipelineState(sprite); e.setVertexBuffer(b, offset: 0, index: 1); e.setFragmentBuffer(b, offset: 0, index: 1); e.setFragmentTexture(glyphs, index: 0)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: l.list.count)
        }
        e.endEncoding()
        if let m = buf.makeBlitCommandEncoder() { m.generateMipmaps(for: film); m.endEncoding() }
        let end = MTLRenderPassDescriptor()
        end.colorAttachments[0].texture = out; end.colorAttachments[0].loadAction = .dontCare; end.colorAttachments[0].storeAction = .store
        guard let f = buf.makeRenderCommandEncoder(descriptor: end) else { return }
        var p = SIMD4<Float>(thermal ? 1 : 0, Float(floor), Float(noise), 0)
        f.setRenderPipelineState(last); f.setFragmentTexture(film, index: 0); f.setFragmentBytes(&p, length: 16, index: 0)
        f.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        f.endEncoding()
    }

    /// 画面の外で焼いて、1枚の絵にする
    func develop(_ layers: [Layer], thermal: Bool, floor: Double, width: Int, height: Int) -> CGImage? {
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        t.usage = [.renderTarget]; t.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let tex = device.makeTexture(descriptor: t), let buf = queue.makeCommandBuffer() else { return nil }
        render(buf, layers, to: tex, thermal: thermal, floor: floor, noise: 1)
        if t.storageMode == .managed, let b = buf.makeBlitCommandEncoder() { b.synchronize(resource: tex); b.endEncoding() }
        buf.commit(); buf.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        tex.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        guard let p = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
