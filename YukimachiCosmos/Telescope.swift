import MetalKit
import SwiftUI

/// 望遠鏡の視野。見る場所と倍率も、ここで持つ
final class TelescopeView: MTKView {
    weak var store: CosmosStore?
    var panel: CGFloat = 0, covered = false
    private var center = CGPoint(x: Cosmos.width / 2, y: Cosmos.height / 2), zoom: CGFloat = 1
    private var link: CADisplayLink?, clock = 0.0, last = CACurrentMediaTime(), moved: CGFloat = 0

    init() {
        super.init(frame: .zero, device: Lens.shared.device)
        colorPixelFormat = .bgra8Unorm
        isPaused = true
        enableSetNeedsDisplay = false
        framebufferOnly = true
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("望遠鏡の視野")
    }
    required init(coder: NSCoder) { fatalError() }
    override func hitTest(_ p: NSPoint) -> NSView? { covered || convert(p, from: superview).x > bounds.width - panel ? nil : super.hitTest(p) }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate(); link = nil
        guard window != nil else { return }
        let l = displayLink(target: self, selector: #selector(refresh))
        l.add(to: .main, forMode: .common)
        link = l
    }
    @objc private func refresh() {
        guard let store, let w = window, w.occlusionState.contains(.visible) else { return }
        store.advance()
        if !covered { draw() }
    }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); if bounds.width > panel { clamp() }; DispatchQueue.main.async { [weak self] in self?.store?.lens.send() } }

    /// 宇宙に余白はないので、いつも画面いっぱいにうめる
    private var fit: CGFloat { max(0.1, max((bounds.width - panel) / Cosmos.width, bounds.height / Cosmos.height)) }
    private var widest: CGFloat { min((bounds.width - panel) / Cosmos.width, bounds.height / Cosmos.height) / fit }
    var scale: CGFloat { fit * zoom }
    var magnification: Double { Double(zoom) }
    private var middle: CGPoint { CGPoint(x: (bounds.width - panel) / 2, y: bounds.height / 2) }
    private func world(_ p: CGPoint) -> CGPoint { CGPoint(x: center.x + (p.x - middle.x) / scale, y: center.y + (p.y - middle.y) / scale) }
    private func clamp() {
        let w = (bounds.width - panel) / scale / 2, h = bounds.height / scale / 2
        center.x = w * 2 >= Cosmos.width ? Cosmos.width / 2 : min(Cosmos.width - w, max(w, center.x))
        center.y = h * 2 >= Cosmos.height ? Cosmos.height / 2 : min(Cosmos.height - h, max(h, center.y))
    }
    func zoom(by k: CGFloat, at p: CGPoint? = nil) {
        let p = p ?? middle, before = world(p)
        zoom = min(9, max(widest, zoom * k))
        let after = world(p)
        center.x += before.x - after.x; center.y += before.y - after.y
        clamp()
        store?.lens.send()
    }
    func resetZoom() { zoom = 1; center = CGPoint(x: Cosmos.width / 2, y: Cosmos.height / 2); clamp(); store?.lens.send() }

    /// かならず draw() から呼ばれるようにする。ほかから描くと currentDrawable が次の1枚に替わらず、画面が止まって見える
    override func draw(_ dirtyRect: NSRect) {
        guard let store, bounds.width > 1, let drawable = currentDrawable, let buf = Lens.shared.queue.makeCommandBuffer() else { return }
        let now = CACurrentMediaTime(), dt = min(0.1, now - last)
        last = now
        if store.running { clock += dt }
        let px = drawableSize.width / bounds.width
        Lens.shared.render(buf, layers(store.cosmos, middle: CGPoint(x: bounds.width / 2 - middle.x, y: 0), size: bounds.size, pixels: px), to: drawable.texture, thermal: store.thermal, floor: Self.floor(store.cosmos), noise: Double(Int(clock * 30) % 211))
        buf.present(drawable)
        buf.commit()
    }
    /// 熱で見るときの、宇宙ぜんたいの明るさ
    static func floor(_ c: Cosmos) -> Double { max(0, min(0.5, (c.heat - 2) / 26)) }

    private func layers(_ c: Cosmos, middle: CGPoint, size: CGSize, pixels: CGFloat) -> [Lens.Layer] {
        Self.layers(c, cam: [Float(center.x + middle.x / scale), Float(center.y), Float(2 * scale / size.width), Float(2 * scale / size.height)], clock: clock, pixels: Double(scale * pixels))
    }
    static func layers(_ c: Cosmos, cam: SIMD4<Float>, clock: Double, pixels: Double) -> [Lens.Layer] {
        func one(_ s: Stage, _ w: Double) -> Lens.Layer {
            var d = Drawing(weight: Float(w)), u = Lens.Uniforms()
            s.draw(&d)
            u.cam = cam; u.misc = [Float(clock.truncatingRemainder(dividingBy: 3600)), Float(pixels), Float(s.era.scene), Float(w)]; u.back = s.back; u.size = s.more
            return Lens.Layer(u: u, list: d.list, world: s.era.human ? c.world : nil)
        }
        if let l = c.leaving { let k = ease(c.blend); return [one(l, 1 - k), one(c.stage, k)] }
        return [one(c.stage, 1)]
    }

    /// いまの視野を、計器をのぞいて写真に撮る
    func shoot() -> CGImage? {
        guard let store, bounds.width > panel + 50 else { return nil }
        let size = CGSize(width: bounds.width - panel, height: bounds.height), k = max(2, 2400 / size.width)
        return Lens.shared.develop(layers(store.cosmos, middle: .zero, size: size, pixels: k), thermal: store.thermal, floor: Self.floor(store.cosmos), width: Int(size.width * k), height: Int(size.height * k))
    }

    // MARK: さわる

    private func at(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
    override func mouseDown(with e: NSEvent) { window?.makeFirstResponder(self); moved = 0 }
    override func mouseDragged(with e: NSEvent) {
        moved += abs(e.deltaX) + abs(e.deltaY)
        guard moved > 4 else { return }
        center.x -= e.deltaX / scale; center.y += e.deltaY / scale
        clamp()
    }
    override func mouseUp(with e: NSEvent) {
        guard moved <= 4, let store else { return }
        let p = world(at(e))
        store.touch(V(p.x, p.y) - Cosmos.middle)
    }
    override func scrollWheel(with e: NSEvent) {
        if e.hasPreciseScrollingDeltas, !e.modifierFlags.contains(.command) {
            center.x -= e.scrollingDeltaX / scale; center.y += e.scrollingDeltaY / scale
            clamp()
        } else { zoom(by: exp(e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.01 : 0.08)), at: at(e)) }
    }
    override func magnify(with e: NSEvent) { zoom(by: 1 + e.magnification, at: at(e)) }
}

struct Telescope: NSViewRepresentable {
    let store: CosmosStore, panel: CGFloat, covered: Bool
    func makeNSView(context: Context) -> TelescopeView {
        let v = TelescopeView()
        v.store = store; v.panel = panel
        store.view = v
        return v
    }
    func updateNSView(_ v: TelescopeView, context: Context) { v.panel = panel; v.covered = covered }
}
