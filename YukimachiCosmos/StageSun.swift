import Foundation

// MARK: - 6 太陽の誕生

/// まわりながら落ちるガス。まわる勢いの弱いものは中心へ、強いものは円盤にのこる
final class SunStage: Stage {
    private struct Gas { var q: V, v: V, h: Double, vh: Double, dust: Bool }
    private static let tilt = 0.36, count = 1000
    private var gas: [Gas] = [], jets: [(q: V, v: V, age: Double)] = []
    private var eaten = 0, lit0: Double?, told = 0, spin = 0.0, spray = 0.0
    private var pull: Double { 950_000 * cosmos.laws.gravity }
    /// 中心の温度（万℃）。集まった重さと重力で上がり、1000 万℃で水素に火がつく
    private var core: Double {
        let squeeze = 3800 * pow(Double(eaten) / Double(Self.count), 0.8) * pow(cosmos.laws.gravity, 0.35) * cosmos.laws.sun
        // 軽い雲でも、ゆっくり縮みながら熱くなっていく
        let slow = squeeze + max(0, 1000 - squeeze) * ramp(p, 0.42, 0.74)
        return lit0 == nil ? min(1000, slow) : 1000 + 500 * cosmos.laws.sun * ramp(t - lit0!, 0, 8)
    }
    private var heat: Double { min(1, core / 1000) }
    private var fire: Double { lit0.map { ramp(t - $0, 0, 3) } ?? 0 }
    override var lit: Int { lit0 == nil ? 9 : 11 }
    override var back: SIMD4<Float> { [Float((1 - ramp(p, 0.12, 0.62)) * (1 - 0.6 * fire)), Float(p), Float(ramp(p, 0.22, 0.6)), Float(fire)] }
    override var title: String { "生まれる太陽" }
    override var readings: [Reading] {
        [.init(label: "中心", value: core / 1700, text: core < 1 ? "冷たい" : "\(Int(core))万℃"), .init(label: "重さ", value: Double(eaten) / 420, text: "\(eaten)"),
         .init(label: "円盤", value: Double(gas.count) / Double(Self.count), text: "\(gas.count)"), .init(label: "核融合", value: fire, text: lit0 == nil ? "まだ" : "点火")]
    }
    private func drop(_ q: V, turn: Double) -> Gas {
        let r = max(20, q.len)
        return Gas(q: q, v: q.unit.side * (pull / r).squareRoot() * turn, h: dice.range(-1, 1) * r * 0.62, vh: 0, dust: dice.chance(0.3))
    }
    override func begin() {
        for _ in 0..<Self.count { gas.append(drop(dice.way() * (60 + 500 * dice.unit().squareRoot()), turn: dice.range(0.05, 0.92))) }
    }
    private func show(_ g: Gas) -> V { V(g.q.x, g.q.y * Self.tilt + g.h * 0.93) }
    override func step(_ dt: Double) {
        spin += dt
        let G = pull, start = 0.25 + 0.75 * ramp(p, 0, 0.12), settle = 0.10 + 0.9 * ramp(p, 0.15, 0.5)
        var i = 0
        while i < gas.count {
            var g = gas[i]
            let r = g.q.len, u = g.q.unit
            g.v -= u * (G / (r * r + 500) * start) * dt
            // ぶつかりあって、上下と出入りの動きだけが消える。まわる動きはのこるので、円盤になる
            let out = g.v.x * u.x + g.v.y * u.y
            g.v -= u * (out * min(1, settle * dt))
            g.vh += (-g.h * G / (r * r * r + 90_000) * start - g.vh * 1.3 * settle) * dt
            g.q += g.v * dt; g.h += g.vh * dt
            // 点火したあとは、光と風が軽いガスを吹きはらう
            if fire > 0, !g.dust { g.v += u * 46 * fire * dt }
            if r < 24, abs(g.h) < 40 { eaten += 1; gas.remove(at: i); continue }
            if r > 900 { gas.remove(at: i); continue }
            gas[i] = g; i += 1
        }
        // 落ちきれないガスは、中心から上下へふき出す
        let blast = ramp(heat, 0.35, 0.7) * (1 - ramp(p, 0.72, 0.9))
        spray += dt * 85 * blast
        while spray > 1 { spray -= 1; let s = dice.chance(0.5) ? 1.0 : -1; jets.append((V(dice.range(-3, 3), 14 * s), V(dice.range(-13, 13) + 16 * s, s * dice.range(230, 330)), 0)) }
        for k in jets.indices { jets[k].q += jets[k].v * dt; jets[k].age += dt }
        jets.removeAll { $0.age > 1.9 }
        func say(_ n: Int, _ now: Bool, _ s: String) { if told < n, now { told = n; cosmos.tell(.event, s) } }
        say(1, p > 0.06, "冷たい雲が、自分の重さでつぶれはじめた")
        say(2, heat > 0.35, "中心が熱くなり、赤ちゃんの星が光りだした")
        if lit0 == nil, heat >= 0.999, p > 0.4 {
            lit0 = t; told = 3
            flash(.zero, 640, [1, 0.88, 0.66], 2.2); wave(.zero, 520, [0.75, 0.48, 0.26], 3.6)
            for _ in 0..<16 { photon(.zero, dice.way(), [1, 0.88, 0.62], speed: 260, life: 2.2, size: 30) }
            cosmos.tell(.event, "水素の核融合がはじまった。太陽に火がともった")
        }
        say(4, p > 0.86, "のこった円盤のちりから、惑星が生まれていく")
        age(dt)
    }
    override func draw(_ d: inout Drawing) {
        let size = (9 + 25 * pow(heat, 0.7)) * (1 + 0.15 * fire) * pow(cosmos.laws.sun, 0.6)
        func put(_ behind: Bool) {
            for g in gas where (g.q.y > 0) == behind {
                // 中心に近いほど、あたためられて明るい
                let near = Float(min(1, 90 / (g.q.len + abs(g.h) + 1))) * Float(0.25 + 0.75 * heat), s = show(g), thin: Float = g.dust ? 1 : Float(1 - 0.75 * fire)
                let c = SIMD3<Float>(0.30, 0.36, 0.62) + (SIMD3<Float>(1, 0.56, 0.24) - SIMD3<Float>(0.30, 0.36, 0.62)) * min(1, near * 1.7 + (g.dust ? 0.3 : 0))
                d.add(.glow, s, 34 - 20 * ramp(p, 0.1, 0.5), c, (0.07 + 0.12 * near) * thin)
                d.add(.glow, s, g.dust ? 4.2 : 3.4, c, (0.45 + 0.5 * near) * thin)
            }
        }
        put(true)
        for j in jets { let k = j.age / 1.9; d.add(.glow, j.q, 10 + 30 * k, [0.42, 0.62, 1], Float((1 - k) * min(1, j.age * 9)) * 0.30) }
        d.add(.glow, .zero, 60 + 210 * heat, [1, Float(0.36 + 0.36 * fire), Float(0.14 + 0.32 * fire)], Float(0.10 + 0.55 * heat))
        if heat > 0.05 { d.add(.sun, .zero, size, [1, 1, 1], Float(ramp(heat, 0.05, 0.3)), a: Float(1 - 0.88 * fire), a2: Float(t)) }
        put(false)
        drawSparks(&d)
    }
    override func touch(_ at: V) {
        flash(at, 80, [0.5, 0.6, 1])
        guard gas.count < Self.count + 300 else { return }
        for _ in 0..<40 { var g = drop(V(at.x, at.y / Self.tilt * 0.5) + dice.way() * dice.range(0, 45), turn: dice.range(0.3, 0.8)); g.h = at.y * 0.5 + dice.range(-20, 20); gas.append(g) }
    }
}
