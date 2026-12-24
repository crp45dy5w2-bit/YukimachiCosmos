import Foundation

/// 地面のようす。7 章と 8 章で受けつぐ
struct Ground { var molten = 1.0, sea = 0.0, green = 0.0, ice = 0.0, cloud = 0.0, lights = 0.0, spin = 0.0 }
extension Drawing {
    mutating func globe(_ at: V, _ r: Double, _ g: Ground, hit: SIMD4<Float> = [0, 0, 1, -1]) {
        add(.planet, at, r, [1, 1, 1], 1, a: Float(g.molten), a2: Float(g.sea), a3: Float(g.green), b: [Float(g.ice), Float(g.cloud), Float(g.lights), Float(g.spin)], c: hit)
    }
}

extension Drawing {
    /// 6 章で生まれた太陽。遠くから、左上を照らす
    mutating func distantSun(_ mass: Double, _ t: Double) {
        let at = V(-405, 268), r = 17 * pow(mass, 0.8)
        add(.glow, at, r * 9, [1, 0.74, 0.44], 0.30)
        add(.sun, at, r, [1, 1, 1], 1, a: Float(0.12 - (mass - 1) * 0.5), a2: Float(t))
    }
}

// MARK: - 7 地球の誕生

/// 円盤の中で、岩がまわりながらぶつかり、育っていく。上下は、ななめから見た奥行き
final class PlanetStage: Stage {
    private struct Rock { var q: V, v: V, size: Double, heat: Double, seed: Double, debris = false }
    private static let tilt = 0.36
    private var rocks: [Rock] = [], mass = 5.0, warm = 0.3, spin = 0.0, moon = 0.0, moonAt = 0.6, struck = false, feed = 0.0, hits = 0
    private var radius: Double { 200 * pow(min(1, mass / 230), 1 / 3) }
    override var lit: Int { 11 }
    override var back: SIMD4<Float> { [Float(1 - ramp(p, 0.5, 1)), Float(p), 0, 0] }
    override var title: String { "生まれたての地球" }
    override var ruler: (Double, String)? { (3200 * max(0.3, radius / 200), "km") }
    override var readings: [Reading] {
        let c = Int(200 + 1500 * warm)
        return [.init(label: "大きさ", value: radius / 200, text: "\(Int(radius / 2))"), .init(label: "地面", value: warm, text: "\(c)℃"), .init(label: "岩", value: Double(rocks.count) / 240, text: "\(rocks.count)"), .init(label: "月", value: moon / 30, text: "\(Int(moon / 0.3))")]
    }
    override func begin() { for _ in 0..<170 { rocks.append(rock(dice.range(110, 640))) } }
    private var pull: Double { 1_900_000 * cosmos.laws.gravity }
    private func rock(_ r: Double) -> Rock {
        let w = dice.way()
        return Rock(q: w * r, v: w.side * (pull / r).squareRoot() * dice.range(0.72, 0.98), size: dice.range(2.5, 9) * (dice.chance(0.12) ? 1.7 : 1), heat: 0, seed: dice.unit())
    }
    private func show(_ q: V) -> V { V(q.x, q.y * Self.tilt) }
    override func step(_ dt: Double) {
        spin += dt * 0.35
        feed += dt * (p < 0.55 ? 9 : p < 0.8 ? 2 : 0)
        while feed > 1 { feed -= 1; rocks.append(rock(dice.range(480, 720))) }
        warm = max(0.27, warm - dt * (warm > 0.72 ? 0.05 : 0.03))
        let R = radius, G = pull, feedMass = 0.017 * (0.6 + 0.8 * p)
        var i = 0
        while i < rocks.count {
            var k = rocks[i]
            let r = k.q.len
            k.v -= k.q.unit * (G / max(900, r * r)) * dt
            k.v *= 1 - (k.debris ? 0.01 : 0.045) * dt
            k.q += k.v * dt
            k.heat = max(0, k.heat - dt * 0.5)
            if k.debris, moon > 0, struck {
                // かけらは、月にひきよせられる
                let m = V(cos(moonAt), sin(moonAt)) * 345, v = m - k.q
                k.v += v.unit * 150 * dt * ramp(p, 0.64, 0.8)
                if v.len < 26 { moon = min(30, moon + 0.42); rocks.remove(at: i); continue }
            }
            if r < R * 0.98 {
                mass += k.size * k.size * feedMass * (k.debris ? 0.1 : 1); hits += 1; warm = min(0.42, warm + 0.004 * k.size / 5)
                flash(show(k.q) + V(0, R * 0.25 * (dice.unit() - 0.5)), 30 + k.size * 7, [1, 0.62, 0.30], 0.6)
                rocks.remove(at: i); continue
            }
            if r > 1500 { rocks.remove(at: i); continue }
            rocks[i] = k; i += 1
        }
        moonAt += dt * 0.62
        // 岩どうしも、たまにくっつく
        if rocks.count > 40, dice.chance(dt * 10) {
            let a = Int(dice.unit() * Double(rocks.count))
            if let b = rocks.indices.first(where: { $0 != a && !rocks[$0].debris && (rocks[$0].q - rocks[a].q).len < 16 }), !rocks[a].debris {
                rocks[a].size = min(16, pow(pow(rocks[a].size, 3) + pow(rocks[b].size, 3), 1 / 3)); rocks[a].heat = 1; flash(show(rocks[a].q), 26, [1, 0.7, 0.4], 0.4); rocks.remove(at: b)
            }
        }
        if p >= 0.60, !struck { smash() }
        if p > 0.85 { mass += (230 - mass) * dt * 0.7; moon += (max(moon, 24) - moon) * dt }
        age(dt)
    }
    private var visitor: V? { p > 0.52 && !struck ? { let k = (p - 0.52) / 0.08; return V(690, 330) * (1 - k * k) + V(radius * 0.7, radius * 0.35) * (k * k) }() : nil }
    private func smash() {
        struck = true; warm = 1; mass += 25; moon = 4
        let at = V(radius * 0.7, radius * 0.35)
        flash(at, 620, [1, 0.90, 0.72], 1.8); wave(at, 480, [1, 0.62, 0.36], 2.6)
        for _ in 0..<130 {
            let r = dice.range(255, 430), a = dice.range(-0.8, 1.6), w = V(cos(a), sin(a))
            rocks.append(Rock(q: w * r, v: w.side * (pull / r).squareRoot() * dice.range(0.96, 1.05), size: dice.range(1.6, 5), heat: 1, seed: dice.unit(), debris: true))
        }
        cosmos.tell(.event, "火星ほどの星がぶつかった。飛びちったかけらが、月になる")
    }
    override func draw(_ d: inout Drawing) {
        func put(_ behind: Bool) {
            for k in rocks where (k.q.y > 0) == behind {
                if k.heat > 0 { d.add(.glow, show(k.q), k.size * 4, [1, 0.45, 0.18], Float(k.heat) * 0.7) }
                d.add(.rock, show(k.q), k.size * (1 - k.q.y / 2600), [0.62, 0.54, 0.47], 1, a: Float(k.heat), a2: Float(k.seed), turn: t * (k.seed - 0.5) * 3)
            }
            if struck, moon > 0, (sin(moonAt) > 0) == behind {
                d.add(.world, show(V(cos(moonAt), sin(moonAt)) * 345), moon, [1, 1, 1], 1, a: 0, a2: Float(max(0, 1 - ramp(p, 0.62, 0.95))), b: [-0.72, 0.38, 0.3, 0])
            }
        }
        d.distantSun(cosmos.laws.sun, t)
        put(true)
        d.add(.glow, .zero, radius * 1.9, [1, 0.42, 0.16], Float(warm) * 0.4)
        d.globe(.zero, radius, Ground(molten: warm, spin: spin))
        put(false)
        if let v = visitor { d.add(.glow, v, 170, [1, 0.45, 0.2], 0.5); d.globe(v, 62, Ground(molten: 0.6, spin: -spin)) }
        drawSparks(&d)
    }
    override func touch(_ at: V) {
        let q = V(at.x, at.y / Self.tilt), r = max(q.len, 40)
        for _ in 0..<5 { rocks.append(Rock(q: q + dice.way() * 14, v: q.unit * -90 + q.unit.side * (pull / r).squareRoot() * 0.35, size: dice.range(5, 12), heat: 1, seed: dice.unit())) }
    }
}

// MARK: - 8 海と陸

/// 気温は、太陽の重さから決まる。海の広さは、水の量と気温から決まる
final class OceanStage: Stage {
    private var g = Ground(molten: 0.36), hit = SIMD4<Float>(0, 0, 1, -1), rained = false, wave1 = 0.0, froze = false, boiled = false
    /// 気温（℃）。明るさは重さの 3.5 乗、温度はその 4 乗根
    private var warmth: Double { 288 * pow(cosmos.laws.sun, 0.875) - 273 - 30 * wave1 }
    override var lit: Int { 12 }
    override var back: SIMD4<Float> { [0, Float(p), 0, 0] }
    override var title: String { "この星のようす" }
    override var ruler: (Double, String)? { (3200 / zoom, "km") }
    private var zoom: Double { 1 + 0.36 * ramp(p, 0, 0.16) }
    override var readings: [Reading] {
        let c = max(warmth, g.molten * 1700)
        return [.init(label: "気温", value: (c + 60) / 160, text: "\(Int(c))℃"), .init(label: "海", value: g.sea, text: "\(Int(g.sea * 100))"), .init(label: "雲", value: g.cloud, text: "\(Int(g.cloud * 100))"), .init(label: "氷", value: g.ice, text: "\(Int(g.ice * 100))")]
    }
    override func step(_ dt: Double) {
        func to(_ v: inout Double, _ goal: Double, _ rate: Double) { v += (goal - v) * min(1, dt * rate) }
        g.spin += dt * 0.16
        if hit.w >= 0 { hit.w += Float(dt); if hit.w > 7 { hit.w = -1 } }
        wave1 = max(0, wave1 - dt * 0.09)
        to(&g.molten, p < 0.10 ? 0.36 : 0, 0.42)
        let w = warmth, dry = ramp(w, 48, 85), wet = cosmos.laws.water
        // 雨がふるまで、水は雲になっている
        let rain = ramp(p, 0.22, 0.62)
        to(&g.sea, rain * (1 - dry) * min(1, wet * 0.70), 0.9)
        to(&g.cloud, (1 - rain) * ramp(p, 0.06, 0.16) * min(1, wet * 1.2) * 0.95 + rain * (0.40 * min(1.2, wet) + 0.55 * dry * min(1, wet)) + 0.4 * wave1, 0.8)
        to(&g.ice, wet < 0.05 ? 0 : min(1, max(0, (24 - w) / 62)) * rain, 0.7)
        let was = p - dt / era.length
        func pass(_ x: Double) -> Bool { was < x && p >= x }
        if pass(0.08) { cosmos.tell(.event, "マグマの海が冷えて、地面がかたまりはじめた") }
        if !rained, p > 0.26 { rained = true; cosmos.tell(.event, wet > 0.05 ? "何百万年もつづく雨がふりはじめた" : "水がない。雨はふらなかった") }
        if pass(0.64), g.ice < 0.8, !boiled { cosmos.tell(.event, g.sea > 0.90 ? "ぜんぶが海の星になった" : g.sea > 0.1 ? "海がみちて、陸がうかんだ" : "海はできなかった") }
        if pass(0.90), !habitable { cosmos.tell(.event, g.sea > 0.9 ? "陸のない星。いのちは、海の中だけで終わった" : "この星に、いのちは生まれなかった") }
        if !froze, g.ice > 0.85 { froze = true; cosmos.tell(.event, "星ぜんたいが、氷にとざされた") }
        if !boiled, p > 0.6, dry > 0.5, wet > 0.05 { boiled = true; cosmos.tell(.event, "暑すぎて、海が蒸発した") }
        age(dt)
    }
    /// 水があって、暑すぎも寒すぎもしない
    private var habitable: Bool { g.sea > 0.1 && g.sea < 0.94 && g.ice < 0.8 && warmth + 30 * wave1 < 50 }
    override func finish() { cosmos.sea = g.sea; cosmos.ice = g.ice; cosmos.town = habitable }
    override func draw(_ d: inout Drawing) {
        let r = 200 * zoom, a = 1.9 + t * 0.11, m = V(cos(a) * 520, sin(a) * 150)
        let moon = { (d: inout Drawing) in d.add(.world, m, 27 - 5 * sin(a), [1, 1, 1], 1, a: 0, b: [-0.72, 0.38, 0.3, 0]) }
        d.distantSun(cosmos.laws.sun, t)
        if sin(a) > 0 { moon(&d) }
        d.add(.glow, .zero, r * 1.9, [1, 0.42, 0.16], Float(g.molten) * 0.5)
        d.globe(.zero, r, g, hit: hit)
        if sin(a) <= 0 { moon(&d) }
        drawSparks(&d)
    }
    override func touch(_ at: V) {
        let r = 200 * zoom, q = at / r
        guard q.len < 0.96 else { return }
        // 画面の向きから、まわっている地面の場所へ
        let z = (1 - q.x * q.x - q.y * q.y).squareRoot(), c = cos(g.spin), s = sin(g.spin)
        hit = [Float(q.x * c - z * s), Float(q.y), Float(q.x * s + z * c), 0]
        flash(at, 240, [1, 0.85, 0.62], 1.1)
        wave1 = min(1, wave1 + 0.5)
        cosmos.tell(.event, "いん石が落ちた。まきあがったちりが、光をさえぎる")
    }
}

// MARK: - 20 太陽系、21 太陽の老い

/// 遠い星ほど、ゆっくりまわる（ケプラーの法則）。大きさと距離は、見やすく縮めてある
class OrbitStage: Stage {
    struct World { let name: String, orbit: Double, size: Double; var at: Double, gone = false }
    struct Comet { var q: V, v: V, life = 0.0 }
    static let tilt = 0.44, sunSize = 25.0
    var worlds: [World] = [], belt: [(r: Double, a: Double, s: Double)] = [], comets: [Comet] = []
    var wide = 1.0, spin = 0.0
    var pull: Double { 330_000 * cosmos.laws.gravity * cosmos.laws.sun }
    func rate(_ r: Double) -> Double { (pull / (r * r * r)).squareRoot() }
    override func begin() {
        let list: [(String, Double, Double)] = [("水星", 60, 4.2), ("金星", 86, 7), ("地球", 116, 7.6), ("火星", 150, 5.4), ("木星", 236, 21), ("土星", 326, 17), ("天王星", 412, 11.5), ("海王星", 492, 11)]
        worlds = list.enumerated().map { World(name: $1.0, orbit: $1.1, size: $1.2, at: Double($0) * 2.1 + 0.4) }
        belt = (0..<230).map { _ in (dice.range(178, 204), dice.range(0, 2 * .pi), dice.range(0.8, 2)) }
    }
    func move(_ dt: Double) {
        spin += dt
        for i in worlds.indices { worlds[i].at += rate(worlds[i].orbit) * dt / (wide * wide) }
        for i in belt.indices { belt[i].a += rate(belt[i].r) * dt / (wide * wide) }
        for i in comets.indices {
            // 近づくほど速くなるので、細かく刻む
            for _ in 0..<4 { let c = comets[i], r = max(12, c.q.len); comets[i].v -= c.q.unit * (pull / (r * r)) * dt / 4; comets[i].q += comets[i].v * dt / 4 }
            comets[i].life += dt
        }
        comets.removeAll { $0.life > 40 || $0.q.len > 1500 || $0.q.len < Self.sunSize * 0.7 }
    }
    func show(_ q: V) -> V { V(q.x, q.y * Self.tilt) }
    func place(_ i: Int) -> V { V(cos(worlds[i].at), sin(worlds[i].at)) * worlds[i].orbit * wide }
    /// 太陽のうしろ側か、手前側だけを描く
    func half(_ d: inout Drawing, behind: Bool, zoom: Double, shift: V, burn: (Int) -> Double) {
        func at(_ q: V) -> V { (show(q) + shift) * zoom }
        for b in belt where (sin(b.a) > 0) == behind { d.add(.glow, at(V(cos(b.a), sin(b.a)) * b.r * wide), b.s * 2.4 * zoom.squareRoot(), [0.72, 0.62, 0.50], 0.7) }
        for (i, w) in worlds.enumerated() where !w.gone && (sin(w.at) > 0) == behind {
            let q = place(i), s = at(q), light = (-show(q)).unit
            d.add(.world, s, w.size * (1 - 0.10 * sin(w.at)) * zoom.squareRoot() * (zoom > 1 ? zoom.squareRoot() : 1), [1, 1, 1], 1, a: Float(i + 1), a2: Float(burn(i)), b: [Float(light.x), Float(light.y), Float(0.25 - 0.55 * sin(w.at)), Float(spin * 0.5)], c: [Float(cosmos.sea), Float(cosmos.ice), 0, 0])
        }
        for c in comets where (c.q.y > 0) == behind {
            let s = at(c.q), away = show(c.q).unit, k = min(1, 190 / c.q.len)
            for j in 0..<40 { let u = Double(j) / 40; d.add(.glow, s + away * (u * 150 * k * zoom), (5 + 11 * u) * zoom.squareRoot(), [0.55, 0.80, 1], Float((1 - u) * 0.20 * k)) }
            d.add(.glow, s, 9, [0.9, 0.97, 1], 1)
        }
    }
    func tracks(_ d: inout Drawing, zoom: Double, shift: V, _ alpha: Float) {
        for w in worlds where !w.gone { d.add(.orbit, shift * zoom, w.orbit * wide * zoom, [0.45, 0.58, 0.78], alpha * 0.7, a: Float(Self.tilt)) }
    }
    func call(_ at: V, zoom: Double) {
        let far = V(at.x, at.y / Self.tilt) / zoom, q = far.len < 330 ? far.unit * 640 : far, r = q.len
        comets.append(Comet(q: q, v: (q.unit * -1 + q.unit.side * (dice.chance(0.5) ? 0.26 : -0.26)) * (2 * pull / r).squareRoot() * 0.9))
        if comets.count > 8 { comets.removeFirst() }
    }
}

final class SolarStage: OrbitStage {
    private var wait = 9.0
    override var lit: Int { 28 }
    override var back: SIMD4<Float> { [0, Float(p), 0, 0] }
    override var title: String { "1 年の長さ" }
    /// はじめは、人のいなくなった地球のそばから、だんだん引いていく
    private var near: Double { 1 - ramp(t, 1.5, 9) }
    private var zoom: Double { exp(log(36.0) * near) }
    private var shift: V { -show(place(2)) * near.squareRoot() }
    override var readings: [Reading] {
        let base = rate(116)
        return [(0, "88 日"), (3, "687 日"), (4, "12 年"), (7, "165 年")].map { i, s in .init(label: worlds.isEmpty ? "" : worlds[i].name, value: worlds.isEmpty ? 0 : min(1, rate(worlds[i].orbit) / base / 2.7), text: cosmos.laws.gravity * cosmos.laws.sun == 1 ? s : String(format: "×%.1f", 1 / (cosmos.laws.gravity * cosmos.laws.sun).squareRoot())) }
    }
    override func step(_ dt: Double) {
        if t - dt <= 0 { cosmos.tell(.event, "八つの星が、太陽のまわりをめぐる") }
        if cosmos.spread, p > 0.42, p - dt / era.length <= 0.42 { cosmos.tell(.event, "ほかの星にも、町の灯りがともっている") }
        move(dt)
        wait -= dt
        if wait < 0 { wait = dice.range(9, 14); call(dice.way() * 700, zoom: 1) }
        age(dt)
    }
    override func draw(_ d: inout Drawing) {
        let zoom = zoom, shift = shift
        // 人が広がった宇宙では、星と星のあいだにも灯りがある
        if cosmos.spread, worlds.count > 5 {
            for (n, i) in [2, 3, 4, 5].enumerated() {
                let q = (show(place(i)) + shift) * zoom, r = 15 + worlds[i].size * 1.5 * zoom.squareRoot()
                for j in 0..<9 { let a = Double(j) * 0.698 + t * (0.5 + 0.1 * Double(n)); d.add(.glow, q + V(cos(a), sin(a) * 0.5) * r, 4.6, [1, 0.84, 0.54], 0.9) }
                guard n > 0 else { continue }
                let from = (show(place(2)) + shift) * zoom, v = q - from
                for j in 0..<5 { let u = (t * 0.07 + Double(j) * 0.2 + Double(n) * 0.07).truncatingRemainder(dividingBy: 1); d.add(.glow, from + v * u, 5, [0.72, 0.90, 1], Float(sin(.pi * u)) * 0.9) }
            }
        }
        tracks(&d, zoom: zoom, shift: shift, 0.40)
        half(&d, behind: true, zoom: zoom, shift: shift) { _ in 0 }
        d.add(.sun, shift * zoom, Self.sunSize * pow(cosmos.laws.sun, 0.8) * zoom, [1, 1, 1], 1, a: Float(0.12 - (cosmos.laws.sun - 1) * 0.5), a2: Float(t))
        half(&d, behind: false, zoom: zoom, shift: shift) { _ in 0 }
        drawSparks(&d)
    }
    override func touch(_ at: V) { call(at, zoom: 1) }
}

final class GiantStage: OrbitStage {
    private var big = 25.0, red = 0.1, shed = 0.0, novaWait = 3.0, burned = false, novas = 0
    override var lit: Int { max(8, 24 - Int(p * 16)) }
    override var back: SIMD4<Float> { [Float(red), Float(p), Float(shed), Float(big)] }
    override var title: String { "太陽のようす" }
    private var zoom: Double { 1 + 1.25 * ramp(p, 0.16, 0.42) * (1 - ramp(p, 0.62, 0.86)) }
    override var readings: [Reading] {
        [.init(label: "半径", value: big / 118, text: p > 0.68 ? "0.01" : "×\(Int(max(1, pow(big / 25, 3.4))))"), .init(label: "表面", value: (p > 0.68 ? 1 : 0.46 - 0.24 * red), text: p > 0.68 ? "10万℃" : "\(Int(5500 - 2600 * red))℃"),
         .init(label: "重さ", value: 1 - 0.46 * shed, text: "\(Int(100 - 46 * shed))"), .init(label: "爆発", value: Double(novas) / 14, text: "\(novas)")]
    }
    override func begin() {
        super.begin()
        // 20 章のつづきの場所から
        if let s = cosmos.leaving as? SolarStage { for i in worlds.indices { worlds[i].at = s.worlds[i].at }; belt = s.belt; comets = s.comets; spin = s.spin }
    }
    override func step(_ dt: Double) {
        let grow = ramp(p, 0.06, 0.46), full = 112 * pow(cosmos.laws.sun, 0.8), was = p - dt / era.length
        func pass(_ x: Double) -> Bool { was < x && p >= x }
        red = 0.1 + 0.9 * ramp(p, 0.05, 0.36)
        let beat = 1 + 0.045 * sin(t * 2.2) * ramp(p, 0.42, 0.5)
        big = 25 * pow(cosmos.laws.sun, 0.8) * (1 - grow) + full * grow * beat
        shed = ramp(p, 0.56, 0.80)
        if p > 0.60 { big = full * beat * pow(1 - ramp(p, 0.60, 0.68), 1.5) + 5 }
        wide = 1 + 0.10 * ramp(p, 0.4, 0.56) + 0.5 * shed
        move(dt)
        if pass(0.08) { cosmos.tell(.event, "太陽の中心で、水素がなくなってきた") }
        for i in worlds.indices where !worlds[i].gone && p < 0.6 && worlds[i].orbit * wide < big * 0.97 {
            worlds[i].gone = true
            let q = show(place(i)) * zoom
            flash(q, 150, [1, 0.8, 0.5], 1.4)
            cosmos.tell(.event, "\(worlds[i].name)が、太陽にのみこまれた")
        }
        if !burned, p > 0.44 { burned = true; if !worlds[2].gone, cosmos.sea > 0.05 { cosmos.tell(.event, "地球の海が、ぜんぶ蒸発した") } }
        if pass(0.60) { flash(.zero, 700, [1, 0.72, 0.5], 2); cosmos.tell(.event, "太陽が外側のガスを手ばなした。惑星状星雲になる") }
        if pass(0.72) { cosmos.tell(.event, "太陽は、地球ほどの大きさの白色矮星になった") }
        if cosmos.spread {
            if p < 0.26 { port = bow.at }
            if pass(0.10) { cosmos.tell(.event, "太陽がふくらみはじめる。超知能が、大きな船をつくった") }
            if pass(0.18) { cosmos.tell(.event, "森も、海も、町も、いきものたちはみんな船にのった") }
            if p > 0.12, p < 0.25, dice.chance(dt * 8) { let q = show(place(2)) * zoom, v = bow.at - q; sparks.append(Spark(pos: q + dice.way() * 6, vel: v, size: 5, grow: 0, tint: dice.chance(0.6) ? [0.42, 1, 0.56] : [1, 0.82, 0.5], kind: .glow, life: 1)) }
            if pass(0.26) { flash(port, 110, [0.9, 0.8, 1], 1.4); cosmos.tell(.event, "船は、ふくらむ太陽から逃れて出発した") }
        }
        novaWait -= dt
        if novaWait < 0 { novaWait = dice.range(1.6, 4); nova(V(dice.range(-560, 560), dice.range(60, 350) * (dice.chance(0.5) ? 1 : -1))) }
        age(dt)
    }
    /// いきものと超知能をのせた船。地球のそばでつくられ、ふくらむ太陽から逃れていく
    private var port = V.zero
    private var bow: (at: V, way: V, thrust: Double) {
        let dock = show(place(2)) * zoom + V(0, 46), far = V(400, 215)
        if p < 0.26 { return (dock, V(1, 0.5).unit, 0) }
        let u = ramp(p, 0.26, 0.48), way = (far - port).unit
        return (port + (far - port) * u + V(300, 190) * pow(max(0, p - 0.60) / 0.4, 2) * 1.6, way, max(0.25, sin(.pi * u)))
    }
    private func nova(_ at: V) {
        novas += 1
        let c: SIMD3<Float> = dice.chance(0.5) ? [0.75, 0.88, 1] : [1, 0.82, 0.68], s = dice.range(60, 150)
        sparks.append(Spark(pos: at, vel: .zero, size: s, grow: 10, tint: c, kind: .star, life: 2.6)); flash(at, s * 1.6, c, 1.2); wave(at, s * 0.7, c * SIMD3(1, 0.7, 0.75), 4.5)
        if novas == 1 { cosmos.tell(.event, "遠くの重い星が、超新星になって爆発した") }
    }
    override func draw(_ d: inout Drawing) {
        let burn = { (i: Int) -> Double in max(0, min(1, (self.big * 2.1 - self.worlds[i].orbit) / 90)) * (self.p < 0.64 ? 1 : max(0, 1 - (self.p - 0.64) * 6)) }
        drawSparks(&d)
        tracks(&d, zoom: zoom, shift: .zero, 0.30)
        half(&d, behind: true, zoom: zoom, shift: .zero, burn: burn)
        if p < 0.68 { d.add(.sun, .zero, big * zoom, [1, 1, 1], 1, a: Float(red), a2: Float(t)) }
        if p > 0.60 { let k = Float(ramp(p, 0.60, 0.70)); d.add(.glow, .zero, 60, [0.7, 0.85, 1], 0.8 * k); d.add(.star, .zero, 30, [0.86, 0.94, 1], k) }
        half(&d, behind: false, zoom: zoom, shift: .zero, burn: burn)
        if cosmos.spread { let b = bow; ark(&d, b.at, 62 * (0.3 + 0.7 * ramp(p, 0.08, 0.22)), way: b.way, thrust: b.thrust, ramp(p, 0.08, 0.13)) }
    }
    override func touch(_ at: V) { nova(at) }
}

// MARK: - 22 冷えていく宇宙

/// 星の寿命は、重さの 2.5 乗に反比例。青い星から消え、赤い小さな星が最後までのこる
final class FadingStage: Stage {
    private struct Star { let r: Double, a: Double, mass: Double, tint: SIMD3<Float>, end: Double }
    private struct Hole { let r: Double, a: Double, size: Double, end: Double; var gone = false }
    private struct Far { let at: V, size: Double, turn: Double }
    private var stars: [Star] = [], holes: [Hole] = [], far: [Far] = [], alive = 1.0, told = 0, tale = 0, extra: [(V, Double)] = []
    override var lit: Int { alive > 0 ? max(2, Int((alive * 20).rounded(.up))) : p < 0.97 ? 2 : 1 }
    override var back: SIMD4<Float> { [Float(alive), Float(p), 0, 0] }
    override var title: String { "のこっているもの" }
    override var ruler: (Double, String)? { (9000, "光年") }
    override var readings: [Reading] {
        let h = holes.filter { !$0.gone }.count
        return [.init(label: "星", value: alive, text: "\(Int(ceil(alive * 100)))%"), .init(label: "穴", value: Double(h) / 13, text: "\(h)"), .init(label: "銀河", value: 1 - ramp(p, 0, 0.36 / cosmos.laws.expansion), text: "\(far.filter { away($0).len < 700 }.count)")]
    }
    override func begin() {
        for i in 0..<1500 {
            let r = 18 + 470 * pow(dice.unit(), 1.35), arm = Double(i % 2) * .pi + log(r / 18) * 2.3, loose = i % 5 < 2
            let m = min(18, 0.13 * pow(1 - dice.unit() * 0.9985, -1 / 1.35)), h = Float(min(1, max(0, (log10(m) + 0.9) / 1.7)))
            let tint: SIMD3<Float> = h < 0.45 ? SIMD3(1, 0.46 + 0.8 * h, 0.26 + 1.0 * h) : SIMD3(1 - 0.75 * (h - 0.45), 0.86 - 0.05 * h, 0.71 + 0.53 * (h - 0.45))
            let life = 10 - 2.5 * log10(m)   // 年の対数
            let end = min(0.5, max(0.02, 0.03 + 0.44 * pow(max(0, (life - 7.2) / 5.1), 1.5) + dice.range(-0.025, 0.025)))
            stars.append(Star(r: r, a: loose ? dice.range(0, 2 * .pi) : arm + dice.range(-0.34, 0.34) + dice.range(-0.2, 0.2), mass: m, tint: tint, end: end))
        }
        for i in 0..<12 { let k = Double(i) / 11; holes.append(Hole(r: dice.range(110, 440), a: dice.range(0, 2 * .pi), size: 7 + 7 * k, end: 0.66 + 0.24 * k)) }
        holes.append(Hole(r: 0, a: 0, size: 25, end: 0.965))
        for _ in 0..<12 { let w = dice.way(); far.append(Far(at: V(w.x * dice.range(330, 560), w.y * dice.range(230, 340)), size: dice.range(10, 24), turn: dice.range(0, 3))) }
    }
    private func away(_ f: Far) -> V { f.at * exp(p * 4.5 * cosmos.laws.expansion) }
    private func show(_ r: Double, _ a: Double) -> V {
        let w = a - t * 5.2 / (r * 0.055 + 3.5), q = V(cos(w) * r, sin(w) * r * 0.46), c = cos(0.24), s = sin(0.24)
        return V(q.x * c - q.y * s, q.x * s + q.y * c)
    }
    override func step(_ dt: Double) {
        alive = Double(stars.filter { $0.end > p }.count) / Double(max(1, stars.count))
        func say(_ n: Int, _ x: Double, _ s: String) { if told < n, p >= x { told = n; cosmos.tell(.event, s) } }
        say(1, 0.03, "ガスがつきて、新しい星が生まれなくなった")
        say(2, 0.16, "青い星と黄色い星が消えた。赤い小さな星がのこる")
        say(3, 0.36, "ほかの銀河は遠ざかり、もう見えない")
        say(4, 0.505, "最後の星が消えた")
        if cosmos.spread {
            if tale < 1, p > 0.24 { tale = 1; cosmos.tell(.event, "船は、のこった赤い星から星へ、あたたかさをもとめて旅をつづける") }
            if tale < 2, p > 0.57 { tale = 2; cosmos.tell(.event, "船は、ブラックホールのそばで、ちいさくあたたまっている") }
            if tale < 3, p > 0.90 { tale = 3; cosmos.tell(.event, "いきものたちは、船の中で眠りについた。超知能だけが起きている") }
        }
        for i in holes.indices where !holes[i].gone && p > holes[i].end {
            holes[i].gone = true
            let q = show(holes[i].r, holes[i].a), big = holes[i].size > 20
            flash(q, big ? 420 : 150, [0.86, 0.92, 1], big ? 2.4 : 1.2); wave(q, big ? 420 : 110, [0.6, 0.75, 1], big ? 3.4 : 1.8)
            for _ in 0..<(big ? 18 : 5) { photon(q, dice.way(), [0.75, 0.85, 1], speed: 190, life: 2.6, size: 30) }
            if i == 0 { cosmos.tell(.event, "ブラックホールが、とても長い時間をかけて蒸発した") }
            if big { cosmos.tell(.event, "最後のブラックホールが消えた") }
        }
        extra = extra.compactMap { $0.1 > dt ? ($0.0, $0.1 - dt) : nil }
        age(dt)
    }
    override func draw(_ d: inout Drawing) {
        for f in far {
            let k = 1 - ramp(p, 0.1, 0.36), q = away(f)
            if abs(q.x) < 700, abs(q.y) < 500 { d.add(.smudge, q, f.size, [1, Float(0.85 - 0.5 * ramp(p, 0, 0.3)), Float(0.9 - 0.8 * ramp(p, 0, 0.25))], Float(k) * 0.9, turn: f.turn) }
        }
        d.add(.glow, .zero, 230, [1, 0.72, 0.42], Float(alive) * 0.42)
        for s in stars {
            let k = s.end - p, q = show(s.r, s.a)
            if k > 0 {
                // 終わりのまえに、少しふくらんで赤くなる
                let old = Float(ramp(k, 0.03, 0)), size = 3.0 + 2.6 * pow(s.mass, 0.32)
                d.add(.glow, q, size * (1 + 1.3 * Double(old)), s.tint + (SIMD3(1, 0.35, 0.2) - s.tint) * old, 0.95)
            } else if s.mass > 0.4 {
                let ash = Float(max(0, 1 - ramp(p, 0.42, 0.66)))
                d.add(.glow, q, 3, [0.45, 0.55, 0.72], 0.42 * ash)
            }
        }
        for h in holes where !h.gone {
            let k = ramp(p, 0.40, 0.54)
            if k > 0 { let slim = 1 - 0.55 * ramp(p, h.end - 0.12, h.end); d.add(.hole, show(h.r, h.a), h.size * slim * (0.4 + 0.6 * k), [1, 0.62, 0.34], Float(k), a: Float(1 - 0.8 * ramp(p, 0.54, 0.75))) }
        }
        if cosmos.spread {
            // はじめは銀河じゅうに。星がへるにつれて、中心へあつまる
            let wide = 1 - 0.80 * ramp(p, 0.30, 0.56), k = Float(1 - ramp(p, 0.90, 0.965))
            for i in 0..<64 { let u = Double(i) / 64, a = Double(i) * 2.399963, q = show((70 + 400 * u.squareRoot()) * wide, a); d.add(.glow, q, 6.5, [1, 0.88, 0.62], (0.62 + 0.38 * Float(sin(t * 1.7 + Double(i)))) * k * (Double(i) / 64 < 1 - 0.7 * ramp(p, 0.56, 0.9) ? 1 : 0)) }
        }
        if cosmos.spread {
            let u = ramp(p, 0.02, 0.56), at = V(-430, -210) + (Self.berth - V(-430, -210)) * u + V(0, 90 * sin(.pi * 2 * u))
            ark(&d, at, 50 + 14 * u, way: (Self.berth - V(-430, -210)).unit, thrust: 0.5 * (1 - ramp(p, 0.45, 0.56)), glow: 1 - 0.35 * ramp(p, 0.5, 0.95))
        }
        for e in extra { d.add(.star, e.0, 26, [1, 0.6, 0.4], Float(min(1, e.1))) }
        drawSparks(&d)
    }
    /// 船が、さいごにとまるところ
    static let berth = V(0, -130)
    override func touch(_ at: V) { extra.append((at, 5)); flash(at, 60, [1, 0.6, 0.4]) }
}

// MARK: - 23 熱的死

/// のこった光の波が、どこまでものびて、消える
final class DeathStage: Stage {
    private struct Wave { var pos: V, way: V, end: Double }
    private var waves: [Wave] = [], last = false, sparksMade = 0
    /// 「ひかりあれ」と言ってからの時間
    private(set) var word: Double?
    static let breath = 4.2
    func speak() { if word == nil { word = 0; cosmos.tell(.event, "「ひかりあれ」") } }
    override var lit: Int { word.map { Int(28 * ramp($0, 0.2, 2.4)) } ?? (p < 0.62 ? 1 : 0) }
    override var back: SIMD4<Float> { [Float(max(0, 1 - p)), Float(p), 0, 0] }
    override var title: String { "のこっているもの" }
    override var readings: [Reading] {
        let k = max(0, 1 - ramp(p, 0, 0.7))
        return [.init(label: "光", value: k, text: k > 0 ? "\(waves.filter { $0.end > p }.count)" : "0"), .init(label: "ちがい", value: k * 0.08, text: "0"), cosmos.spread ? .init(label: "答え", value: ramp(p, 0.1, 0.9), text: p < 0.9 ? "まだない" : "ある") : .init(label: "できごと", value: 0, text: "0")]
    }
    override func begin() { for i in 0..<11 { waves.append(Wave(pos: V(dice.range(-560, 560), dice.range(-330, 330)), way: dice.way(), end: 0.12 + 0.053 * Double(i))) } }
    override func step(_ dt: Double) {
        for i in waves.indices { waves[i].pos += waves[i].way * 26 * dt }
        if cosmos.spread {
            func pass(_ x: Double) -> Bool { p > x && p - dt / era.length <= x }
            if pass(0.10) { cosmos.tell(.event, "超知能は、ひとつの問いを考えつづけている。もう一度、はじめられるだろうか") }
            if pass(0.34) { cosmos.tell(.event, "眠るいきものたちに、宇宙のはじまりの話をしている") }
            if pass(0.50) { cosmos.tell(.event, "のこった光を、ひとつずつ船にあつめていく") }
            if pass(0.90) { cosmos.tell(.event, "答えが、見つかった") }
            // のこった光が、船へあつまる
            if p > 0.48, p < 0.92, dice.chance(dt * 5) { let a = dice.way() * dice.range(300, 620), l = dice.range(3, 5); sparks.append(Spark(pos: a, vel: a * (-1 / l), size: 5, grow: 0, tint: [1, 0.74, 0.52], kind: .glow, life: l)) }
            if let w = word { word = w + dt; if w + dt >= Self.breath { cosmos.reborn = true } }
        }
        if !last, p >= 0.64 { last = true; cosmos.tell(.event, "最後の灯りが消えた") }
        age(dt)
    }
    override func draw(_ d: inout Drawing) {
        for w in waves where w.end > p {
            let k = min(1, (w.end - p) * 9) * min(1, t * 0.5)
            d.add(.photon, w.pos, 44 + 420 * p, [0.85 - 0.3 * Float(p), 0.30, 0.26], Float(k) * 0.5, a: Float(1 + 9 * p), turn: atan2(w.way.y, w.way.x))
        }
        drawSparks(&d)
        if cosmos.spread {
            // さいごは光が一点にちぢむ。その点が、つぎの宇宙のはじまりになる
            let w = word ?? 0, at = FadingStage.berth * (1 - ramp(p, 0, 0.3))
            ark(&d, at, 64 + 60 * ramp(p, 0.05, 0.5), glow: 0.65 - 0.25 * ramp(p, 0.4, 0.8) + 0.35 * ramp(p, 0.88, 1) + 1.1 * ramp(w, 0, 1.4), squeeze: ramp(w, 1.2, 3.6), 1 - ramp(w, 3.9, 4.2) * 0.3)
        }
    }
    override func touch(_ at: V) {
        if cosmos.spread { flash(at, 40, [1, 0.8, 0.6]); let l = 2.5; sparks.append(Spark(pos: at, vel: at * (-1 / l), size: 7, grow: 0, tint: [1, 0.86, 0.64], kind: .glow, life: l)); return }
        sparksMade += 1
        if sparksMade == 1 { cosmos.tell(.event, p < 0.62 ? "まだ、少しだけ" : "もう、なにも起きない") }
    }
}
