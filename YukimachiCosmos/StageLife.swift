import Foundation

func hue(_ h: Double, _ s: Double = 0.6, _ v: Double = 1) -> SIMD3<Float> {
    func c(_ k: Double) -> Float { let x = (h + k).truncatingRemainder(dividingBy: 1) * 6; return Float(v * (1 - s + s * min(1, max(0, abs(x - 3) - 1)))) }
    return [c(0), c(2.0 / 3), c(1.0 / 3)]
}

// MARK: - 9 生命の誕生

/// 海の底の、熱い水のわき出し口。四種類の部品がつながって「くさり」になり、くさりを型にして写しができる。
/// 写しまちがいも起きる。膜につつまれたくさりが増えると、細胞はふたつにわかれる
final class LifeStage: Stage {
    private struct Part { var pos: V, vel: V, k: Int }
    private struct Chain { var seq: [Int], copy: [Int?], pts: [V], vel: [V], home = -1, age = 0.0 }
    private struct Cell { var pos: V, vel: V, r: Double, seed: Double, age = 0.0 }
    private var parts: [Part] = [], chains: [Chain] = [], cells: [Cell] = [], told = 0, copies = 0, slips = 0, splits = 0, smoke = 0.0
    private static let tints: [SIMD3<Float>] = [[1, 0.62, 0.42], [0.52, 0.80, 1], [0.58, 0.92, 0.58], [0.96, 0.80, 0.42]]
    private static let letters = [El.letter(0), El.letter(1), El.letter(2), El.letter(3)]   // A U G C
    private static let mouth = V(0, -330)
    override var lit: Int { 12 }
    override var back: SIMD4<Float> { [1, Float(p), 0, 0] }
    override var title: String { "熱い海の底" }
    override var readings: [Reading] {
        let long = chains.map(\.seq.count).max() ?? 0
        return [.init(label: "くさり", value: Double(chains.count) / 64, text: "\(chains.count)"), .init(label: "長さ", value: Double(long) / 14, text: "\(long)"),
                .init(label: "写し", value: Double(copies) / 120, text: "\(copies)"), .init(label: "細胞", value: Double(cells.count) / 16, text: "\(cells.count)")]
    }
    override func begin() { for _ in 0..<150 { parts.append(Part(pos: V(dice.range(-560, 560), dice.range(-330, 350)), vel: dice.way() * 30, k: Int(dice.unit() * 4))) } }
    private func start(_ seq: [Int], _ at: V, home: Int = -1) {
        let w = dice.way()
        chains.append(Chain(seq: seq, copy: Array(repeating: nil, count: seq.count), pts: seq.indices.map { at + w * Double($0) * 13 }, vel: Array(repeating: .zero, count: seq.count), home: home))
    }
    override func step(_ dt: Double) {
        smoke -= dt
        while smoke < 0 {
            smoke += 0.07
            sparks.append(Spark(pos: Self.mouth + V(dice.range(-16, 16), 0), vel: V(dice.range(-16, 16), dice.range(70, 130)), size: 18, grow: 60, tint: [0.16, 0.12, 0.13], kind: .glow, life: 3.4))
            // 熱い水が、新しい部品をはこんでくる
            if parts.count < 190 { parts.append(Part(pos: Self.mouth + V(dice.range(-30, 30), 20), vel: V(dice.range(-70, 70), dice.range(110, 220)), k: Int(dice.unit() * 4))) }
        }
        for i in parts.indices {
            parts[i].vel = parts[i].vel * (1 - 0.5 * dt) + dice.way() * 90 * dt.squareRoot() * 0.35
            parts[i].pos += parts[i].vel * dt
            if abs(parts[i].pos.x) > 590 { parts[i].vel.x *= -1; parts[i].pos.x = parts[i].pos.x > 0 ? 590 : -590 }
            if abs(parts[i].pos.y) > 370 { parts[i].vel.y *= -1; parts[i].pos.y = parts[i].pos.y > 0 ? 370 : -370 }
        }
        // 部品どうしが出会うと、くさりのはじまりになる
        if chains.count < 10 + Int(18 * p), dice.chance(dt * 5), parts.count > 3 {
            let i = Int(dice.unit() * Double(parts.count)), a = parts[i]
            if let j = near(a.pos, 60, where: { _ in true }, but: i) { let b = parts[j]; start([a.k, b.k], a.pos); flash(a.pos, 34, [1, 0.8, 0.5], 0.5); parts.remove(at: max(i, j)); parts.remove(at: min(i, j)) }
        }
        // くさりどうしは、電気でしりぞけあう
        let mids = chains.map { c in c.pts.reduce(V.zero, +) / Double(c.pts.count) }
        for i in chains.indices where chains[i].home < 0 {
            var f = V.zero
            for j in chains.indices where j != i { let v = mids[i] - mids[j], r = v.len; if r < 110 { f += v.unit * (110 - r) * 1.3 } }
            if mids[i].y < -180 { f.y += 60 }
            for k in chains[i].vel.indices { chains[i].vel[k] += f * dt }
        }
        var born: [([Int], V, Int)] = []
        for c in chains.indices {
            chains[c].age += dt
            let n = chains[c].seq.count
            for k in 0..<n {
                var f = dice.way() * 60
                if k + 1 < n { let v = chains[c].pts[k + 1] - chains[c].pts[k]; f += v.unit * (v.len - 13) * 60 }
                if k > 0 { let v = chains[c].pts[k - 1] - chains[c].pts[k]; f += v.unit * (v.len - 13) * 60 }
                // まっすぐに近いほうが、らく
                if k > 0, k + 1 < n { f += ((chains[c].pts[k - 1] + chains[c].pts[k + 1]) * 0.5 - chains[c].pts[k]) * 9 }
                if chains[c].home >= 0 { let o = cells[chains[c].home], v = o.pos - chains[c].pts[k], r = v.len; f += (o.vel - chains[c].vel[k]) * 3; if r > o.r - 12 { f += v.unit * (r - o.r + 12) * 40 } }
                else { let q = chains[c].pts[k]; if abs(q.x) > 540 { f.x -= q.x }; if abs(q.y) > 320 { f.y -= q.y } }
                chains[c].vel[k] = (chains[c].vel[k] + f * dt) * (1 - 1.6 * dt)
                chains[c].pts[k] += chains[c].vel[k] * dt
            }
            // はしに部品がつく。ある長さになると、型として写しをつくりはじめる
            let goal = 7 + c % 6
            if n < goal, dice.chance(dt * (1.2 + 2.2 * p)), let j = near(chains[c].pts[n - 1], chains[c].home >= 0 ? 170 : 70, where: { _ in true }) {
                let q = chains[c].pts[n - 1] + (chains[c].pts[n - 1] - chains[c].pts[max(0, n - 2)]).unit * 13
                chains[c].seq.append(parts[j].k); chains[c].copy.append(nil); chains[c].pts.append(q); chains[c].vel.append(chains[c].vel[n - 1]); parts.remove(at: j)
            } else if n >= min(goal, 7), chains[c].home >= 0 || chains.count < 34, chains.count < 64, let k = chains[c].copy.firstIndex(of: nil), dice.chance(dt * 6) {
                // A は U と、G は C と組になる。ときどき、まちがえる
                let want = [1, 0, 3, 2][chains[c].seq[k]], slip = dice.chance(0.03)
                if let j = near(chains[c].pts[k], 150, where: { slip ? $0 != want : $0 == want }) { chains[c].copy[k] = parts[j].k; if slip { slips += 1 }; parts.remove(at: j) }
                if chains[c].copy.allSatisfy({ $0 != nil }) {
                    born.append((chains[c].copy.map { $0! }, chains[c].pts[0], chains[c].home)); copies += 1
                    chains[c].copy = Array(repeating: nil, count: chains[c].seq.count); flash(chains[c].pts[n / 2], 60, [0.7, 0.95, 1], 0.7)
                }
            }
        }
        for b in born { start(b.0, b.1 + V(0, 14), home: b.2) }
        // ひとりぼっちのくさりは、いつか水にほどける
        chains.removeAll { c in if c.home < 0, c.age > 16 { for k in c.seq.indices where parts.count < 200 { parts.append(Part(pos: c.pts[k], vel: .zero, k: c.seq[k])) }; return true }; return false }
        // 油のような分子が膜になって、くさりをつつむ
        if p > 0.36, cells.count < 6, dice.chance(dt * 1.6), let c = chains.indices.filter({ chains[$0].home < 0 && chains[$0].seq.count >= 6 }).randomElement(using: &dice) {
            let m = chains[c].pts.reduce(V.zero, +) / Double(chains[c].pts.count)
            cells.append(Cell(pos: m, vel: .zero, r: 44, seed: dice.range(0, 9))); chains[c].home = cells.count - 1; wave(m, 60, [0.45, 0.80, 0.70], 1.2)
        }
        for i in cells.indices {
            cells[i].age += dt
            let own = chains.filter { $0.home == i }.count
            cells[i].r += (min(70, 38 + Double(own) * 7) - cells[i].r) * dt
            cells[i].vel = (cells[i].vel + dice.way() * 90 * dt - cells[i].pos * 0.03 * dt) * (1 - 0.6 * dt)
            for j in cells.indices where j != i { let v = cells[i].pos - cells[j].pos, d = cells[i].r + cells[j].r + 8 - v.len; if d > 0 { cells[i].vel += v.unit * d * 3 * dt } }
            cells[i].pos += cells[i].vel * dt
        }
        if let i = cells.indices.first(where: { i in cells[i].age > 1.6 && cells.count < 18 && chains.filter { $0.home == i }.count >= 3 }) {
            let a = dice.way(), o = cells[i]
            cells[i].pos -= a * 26; cells[i].vel -= a * 30; cells[i].age = 0
            cells.append(Cell(pos: o.pos + a * 26, vel: o.vel + a * 30, r: o.r * 0.75, seed: dice.range(0, 9)))
            for (n, c) in chains.indices.filter({ chains[$0].home == i }).enumerated() where n % 2 == 1 { chains[c].home = cells.count - 1; for k in chains[c].pts.indices { chains[c].pts[k] += a * 40 } }
            splits += 1; flash(o.pos, 120, [0.6, 1, 0.85], 0.9)
        }
        func say(_ n: Int, _ now: Bool, _ s: String) { if told < n, now { told = n; cosmos.tell(.event, s) } }
        say(1, t > 1.2, "熱い水のわき出し口で、分子がつながりはじめた")
        say(2, copies > 0, "自分の写しをつくる、くさりができた")
        say(3, !cells.isEmpty, "うすい膜が、くさりをつつんだ。最初の細胞")
        say(4, splits > 0, "細胞が、ふたつにわかれた。いのちのはじまり")
        say(5, p > 0.86 && slips > 0, "写しまちがいが \(slips) 回。ここから、ちがう姿が生まれていく")
        age(dt)
    }
    private func near(_ at: V, _ reach: Double, where ok: (Int) -> Bool, but: Int = -1) -> Int? {
        var best = -1, r = reach * reach
        for i in parts.indices where i != but && ok(parts[i].k) { let v = parts[i].pos - at, d = v.x * v.x + v.y * v.y; if d < r { r = d; best = i } }
        return best < 0 ? nil : best
    }
    override func draw(_ d: inout Drawing) {
        drawSparks(&d)
        for q in parts { d.add(.ball, q.pos, 6.5, Self.tints[q.k] * 0.8, 0.85, a: -1) }
        for c in cells {
            d.add(.glow, c.pos, c.r * 1.7, [0.20, 0.52, 0.46], 0.40)
            let n = Int(c.r * 0.95)
            for k in 0..<n {
                let a = Double(k) / Double(n) * 2 * .pi, r = c.r * (1 + 0.05 * sin(a * 3 + t * 1.3 + c.seed) + 0.03 * sin(a * 5 - t + c.seed)), w = V(cos(a), sin(a))
                // 膜は、頭を外と内に向けた二重の列
                d.add(.ball, c.pos + w * r, 3.1, [0.46, 0.88, 0.74], 0.95, a: -1); d.add(.ball, c.pos + w * (r - 8), 2.6, [0.34, 0.68, 0.60], 0.8, a: -1)
            }
        }
        for c in chains {
            for k in c.seq.indices {
                if k + 1 < c.seq.count { let v = c.pts[k + 1] - c.pts[k]; d.add(.bond, c.pts[k] + v * 0.5, v.len * 0.5, [0.8, 0.86, 0.95], 0.8, a: 1.6, turn: atan2(v.y, v.x)) }
                if let m = c.copy[k] { let s = (c.pts[min(k + 1, c.pts.count - 1)] - c.pts[max(0, k - 1)]).unit.side; d.add(.ball, c.pts[k] + s * 12, 5.6, Self.tints[m], 0.9, a: -1) }
            }
            for k in c.seq.indices { d.add(.glow, c.pts[k], 18, Self.tints[c.seq[k]], 0.25); d.add(.ball, c.pts[k], 8.6, Self.tints[c.seq[k]], 1, a: Float(Self.letters[c.seq[k]].rawValue)) }
        }
    }
    override func touch(_ at: V) { flash(at, 90, [1, 0.8, 0.55]); for _ in 0..<14 where parts.count < 230 { parts.append(Part(pos: at, vel: dice.way() * dice.range(40, 120), k: Int(dice.unit() * 4))) } }
}

// MARK: - 10 進化

/// 食べて、ふえて、少しずつ変わる。体の大きさは酸素の量でかぎられ、足のあるものだけが陸の草にとどく
final class EvolutionStage: Stage {
    struct Gene { var size = 3.0, segs = 1.0, fin = 0.0, leg = 0.0, hunt = 0.0, hue = 0.4, mind = 0.0 }
    private struct Beast { var g: Gene, pos: V, vel: V, spine: [V], food = 1.0, age = 0.0, phase: Double, human = false }
    private var beasts: [Beast] = [], algae: [V] = [], grass = [Double](repeating: 0, count: 46), oxygen = 0.0, told = 0, dust = 0.0, fell = false, landed = false, births = 0
    override var lit: Int { 14 }
    private var ice: Double { ramp(p, 0.24, 0.28) * (1 - ramp(p, 0.33, 0.38)) }
    override var back: SIMD4<Float> { [Float(oxygen), Float(p), Float(ice), Float(dust)] }
    override var title: String { "いのちの海と陸" }
    override var readings: [Reading] {
        let kinds = Set(beasts.map { Int($0.g.hue * 9) * 100 + Int($0.g.segs / 2) * 10 + ($0.g.leg > 0.4 ? 1 : 0) }).count, big = beasts.map(\.g.size).max() ?? 0
        return [.init(label: "酸素", value: oxygen, text: "\(Int(oxygen * 21))%"), .init(label: "生き物", value: Double(beasts.count) / 46, text: "\(beasts.count)"), .init(label: "種類", value: Double(kinds) / 26, text: "\(kinds)"), .init(label: "大きさ", value: big / 26, text: String(format: "%.0f", big * big / 9))]
    }
    /// 地面の高さ。0 が海面。Shader.swift とそろえる
    static func ground(_ x: Double) -> Double { -270 + 350 * ease((x + 250) / 700) + 13 * sin(x * 0.021) + 7 * sin(x * 0.053 + 1) }
    private static func grassX(_ i: Int) -> Double { 205 + Double(i) * 8.6 }
    override func begin() {
        for _ in 0..<26 { add(Gene(size: dice.range(2.6, 3.6), hue: dice.range(0.35, 0.6)), V(dice.range(-560, 60), dice.range(-230, -30))) }
        for _ in 0..<70 { algae.append(water()) }
    }
    private func water() -> V { let x = dice.range(-590, 130); return V(x, dice.range(max(-250, Self.ground(x) + 12), -8)) }
    private func add(_ g: Gene, _ at: V, human: Bool = false) {
        let n = max(1, Int(g.segs.rounded()))
        beasts.append(Beast(g: g, pos: at, vel: dice.way() * 20, spine: (0..<n).map { at - V(Double($0) * g.size, 0) }, phase: dice.range(0, 6), human: human)); births += 1
    }
    private func child(_ a: Gene) -> Gene {
        var g = a
        func n(_ s: Double) -> Double { dice.range(-s, s) }
        let big = 3 + 21 * pow(oxygen, 1.7) * (fell ? 0.72 : 1)
        g.size = min(big, max(2.4, g.size * (1 + n(0.24)) + (big - g.size) * dice.range(-0.05, 0.17))); g.segs = min(1 + oxygen * 9, max(1, g.segs + n(1.0) + (1 + oxygen * 6 - g.segs) * 0.12))
        if oxygen < 0.35 { g.segs = min(g.segs, 1 + max(0, oxygen - 0.12) * 5) }
        g.fin = min(1, max(0, g.fin + n(0.16) + 0.015)); g.leg = min(1, max(0, g.leg + n(0.17))); g.hunt = min(1, max(0, g.hunt + n(0.18)))
        g.hue = (g.hue + n(0.07) + 1).truncatingRemainder(dividingBy: 1); if p > 0.76 { g.mind = min(1, max(0, g.mind + n(0.1) + 0.05)) }
        return g
    }
    override func step(_ dt: Double) {
        // 小さな緑が光をあびて、酸素を出す
        if algae.count < Int(110 * (1 - 0.75 * ice) * (1 - 0.6 * dust)), dice.chance(dt * 34) { algae.append(water()) }
        if ice > 0.5, algae.count > 40, dice.chance(dt * 20) { algae.removeFirst() }
        oxygen = min(1, max(oxygen + dt * 0.028 * Double(algae.count) / 90, ramp(p, 0.04, 0.62) * 0.9))
        dust = max(0, dust - dt * 0.13)
        for i in grass.indices { grass[i] = min(1, grass[i] + dt * 0.16 * ramp(oxygen, 0.5, 0.8) * (1 - dust)) }
        for i in algae.indices { algae[i] += V(sin(t * 0.7 + algae[i].y * 0.05) * 7, cos(t * 0.5 + algae[i].x * 0.04) * 4) * dt }

        var eaten = Set<Int>()
        for i in beasts.indices where !eaten.contains(i) {
            var b = beasts[i]
            b.age += dt
            let shore = b.g.leg > 0.4, onLand = Self.ground(b.pos.x) > -4
            var goal: V?, near = 380.0
            if b.human { goal = V(330 + 40 * sin(t * 0.3 + b.phase * 2), 0) }
            else if b.g.hunt > 0.55, b.g.size > 5 {
                for j in beasts.indices where j != i && !eaten.contains(j) && !beasts[j].human && beasts[j].g.size < b.g.size * 0.72 && (shore || Self.ground(beasts[j].pos.x) < -8) {
                    let r = (beasts[j].pos - b.pos).len
                    if r < near { near = r; goal = beasts[j].pos }
                    if r < b.g.size * 1.1 + beasts[j].g.size, b.food < 2.2 { eaten.insert(j); b.food += 0.35 + beasts[j].g.size / b.g.size; break }
                }
            }
            if goal == nil {
                if shore, onLand || b.phase < 4 {
                    for (k, h) in grass.enumerated() where h > 0.4 { let r = abs(Self.grassX(k) - b.pos.x); if r < near { near = r; goal = V(Self.grassX(k), 0) }; if r < b.g.size + 5 { grass[k] = 0; b.food += 0.42 } }
                }
                if goal == nil {
                    for k in algae.indices { let r = (algae[k] - b.pos).len; if r < near { near = r; goal = algae[k] } }
                    if let k = algae.indices.first(where: { (algae[$0] - b.pos).len < b.g.size + 5 }) { algae.remove(at: k); b.food += 1.2 / (1 + b.g.size * 0.05) }
                }
            }
            let speed = onLand && shore ? 16 + 44 * b.g.leg : 20 + 60 * b.g.fin + (b.g.segs < 2 ? 8 : 0)
            if let q = goal { b.vel += ((q - b.pos).unit * speed - b.vel) * min(1, dt * 1.6) } else { b.vel += dice.way() * 40 * dt }
            b.pos += b.vel * dt
            let g = Self.ground(b.pos.x)
            if g > -4 {
                if !shore { b.pos.x = min(b.pos.x, 128); b.vel.x = -abs(b.vel.x) }
                b.pos.y = g + b.g.size * (0.7 + b.g.leg)
            } else { b.pos.y = min(-5, max(g + b.g.size, b.pos.y)) }
            b.pos.x = min(590, max(-590, b.pos.x))
            b.spine[0] = b.pos
            let gap = max(2, b.g.size * 0.82)
            for k in 1..<max(1, b.spine.count) {
                var v = b.spine[k] - b.spine[k - 1]
                if g <= -4 { v += b.vel.unit.side * sin(t * (4 + b.g.fin * 5) - Double(k) * 0.9 + b.phase) * b.g.size * 0.10 }
                b.spine[k] = b.spine[k - 1] + v.unit * gap
                let h = Self.ground(b.spine[k].x) + b.g.size * (0.7 + b.g.leg); if b.spine[k].y < h { b.spine[k].y = h }
            }
            b.food -= dt * (0.050 + 0.0008 * b.g.size + 0.02 * b.g.leg * (onLand ? 0 : 1))
            beasts[i] = b
        }
        for i in eaten.sorted(by: >) { beasts.remove(at: i) }
        let room = Int(46 * (1 - 0.35 * ice))
        for i in beasts.indices where beasts[i].food > 1.5 && beasts[i].age > 1.2 && beasts.count < room && !beasts[i].human { beasts[i].food -= 0.85; add(child(beasts[i].g), beasts[i].pos + dice.way() * beasts[i].g.size) }
        // 満員なら、古いものから席をゆずる
        if beasts.count >= room, dice.chance(dt * 5), let k = beasts.indices.filter({ !beasts[$0].human }).max(by: { beasts[$0].age < beasts[$1].age }) { beasts.remove(at: k) }
        beasts.removeAll { !$0.human && ($0.food < 0 || $0.age > 26) }
        while beasts.count < 14 { let g = beasts.filter { !$0.human }.randomElement(using: &dice)?.g ?? Gene(); add(child(g), water()) }

        // 足のあるものが、岸をこえる
        if p > 0.50, !beasts.contains(where: { $0.g.leg > 0.4 && $0.pos.x > 170 }) {
            if let i = beasts.indices.filter({ beasts[$0].g.segs > 2 }).max(by: { beasts[$0].g.leg < beasts[$1].g.leg }), dice.chance(dt * 1.5) { beasts[i].g.leg = max(0.5, beasts[i].g.leg); beasts[i].phase = 1 }
        }
        if !landed, beasts.contains(where: { $0.g.leg > 0.4 && $0.pos.x > 190 }) { landed = true }
        if !fell, p > 0.70 { fell = true; strike(V(-120, -40), big: true) }
        if p > 0.89, !beasts.contains(where: \.human) {
            for k in 0..<5 { var g = Gene(); g.size = 7; g.leg = 1; g.mind = 1; add(g, V(300 + Double(k) * 26, 0), human: true) }
        }
        func say(_ n: Int, _ now: Bool, _ s: String) { if told < n, now { told = n; cosmos.tell(.event, s) } }
        if oxygen > 0.12 { cosmos.find("O2", quiet: true) }
        say(1, oxygen > 0.12, "小さな緑が光をあびて、酸素を出しはじめた")
        say(2, p > 0.26, "星ぜんたいが、凍りかけた")
        say(3, p > 0.36 && (beasts.map(\.g.segs).max() ?? 0) > 2.5, "たくさんの細胞が集まって、ひとつの体になった")
        say(4, landed && p > 0.48, "足のあるものが、陸へ上がった")
        say(5, fell, "大きないん石が落ちた。大きな体の生き物が、いなくなった")
        say(6, p > 0.89, "二本の足で立ち、火をつかう者があらわれた")
        age(dt)
    }
    private func strike(_ at: V, big: Bool) {
        flash(at, big ? 640 : 260, [1, 0.86, 0.62], big ? 2.2 : 1.2); wave(at, big ? 460 : 160, [1, 0.56, 0.30], 2.6)
        dust = min(1, dust + (big ? 1 : 0.35))
        beasts.removeAll { !$0.human && (big ? $0.g.size > 10 && dice.chance(0.94) : ($0.pos - at).len < 120) }
    }
    override func draw(_ d: inout Drawing) {
        for q in algae { d.add(.glow, q, 6, [0.30, 0.86, 0.50], 0.8) }
        for (i, h) in grass.enumerated() where h > 0.03 {
            let x = Self.grassX(i), y = Self.ground(x), top = (10 + 13 * Double((i * 7) % 5) / 4) * h
            d.add(.bond, V(x, y + top * 0.5), top * 0.5, [0.18, 0.52, 0.26], 1, a: 1.5, turn: .pi / 2 + 0.12 * sin(t + Double(i)))
            d.add(.glow, V(x, y + top), 7 + 9 * h, [0.20, 0.62, 0.30], 0.55)
        }
        for b in beasts { if b.human { person(&d, b) } else { body(&d, b) } }
        if beasts.contains(where: \.human) { let q = V(352, Self.ground(352) + 5), f = 1 + 0.15 * sin(t * 13); d.add(.glow, q, 120 * f, [1, 0.50, 0.18], 0.55); d.add(.glow, q + V(0, 4), 22 * f, [1, 0.80, 0.45], 1) }
        drawSparks(&d)
    }
    private func body(_ d: inout Drawing, _ b: Beast) {
        let g = b.g, c = hue(g.hue, 0.55, 0.95), n = b.spine.count, k = Float(min(1, b.age * 3))
        d.add(.glow, b.pos, g.size * 3.2, c, 0.28 * k)
        for i in stride(from: n - 1, through: 0, by: -1) {
            let u = n == 1 ? 0.3 : Double(i) / Double(n - 1), r = g.size * (n == 1 ? 1 : 0.42 + 0.72 * sin(.pi * (0.22 + 0.74 * u))) * (i == n - 1 && n > 2 ? 0.6 : 1), q = b.spine[i]
            let along = (i > 0 ? b.spine[i - 1] - q : q - (n > 1 ? b.spine[1] : q - b.vel)).unit
            if g.fin > 0.25, n > 2, i == n / 3 || i == n - 1 {
                for s in [-1.0, 1] { let w = (along.side * s - along * 0.6).unit, l = r * (0.9 + g.fin * 1.5); d.add(.bond, q + w * l * 0.7, l, c * 0.62, 0.8 * k, a: Float(r * 0.42), turn: atan2(w.y, w.x)) }
            }
            if g.leg > 0.4, n > 1, i > 0, i % 2 == 1 || n < 4 {
                let l = g.size * (0.8 + g.leg), a = -.pi / 2 + 0.5 * sin(t * 7 + b.phase + Double(i) * 1.7); let w = V(cos(a), sin(a))
                d.add(.bond, q + w * l * 0.6, l * 0.6, c * 0.6, k, a: Float(max(1, g.size * 0.16)), turn: a)
            }
            d.add(.ball, q, r, c * Float(1 - 0.35 * u), k, a: -1)
        }
        if g.size > 5 { let f = b.vel.unit; d.add(.ball, b.pos + f * g.size * 0.35 + V(0, g.size * 0.25), g.size * 0.24, [0.95, 0.97, 1], k, a: -1); d.add(.ball, b.pos + f * g.size * 0.44 + V(0, g.size * 0.25), g.size * 0.12, [0.03, 0.04, 0.08], k, a: -1) }
        if g.hunt > 0.55, g.size > 5 { let f = b.vel.unit; d.add(.bond, b.pos + f * g.size * 0.95 - V(0, g.size * 0.2), g.size * 0.35, [1, 0.42, 0.36], k, a: Float(g.size * 0.10), turn: atan2(f.y, f.x)) }
    }
    private func person(_ d: inout Drawing, _ b: Beast) {
        let q = V(b.pos.x, Self.ground(b.pos.x)), s = sin(t * 5 + b.phase) * min(1, abs(b.vel.x) / 12), c: SIMD3<Float> = [0.96, 0.72, 0.52], k = Float(min(1, b.age))
        func line(_ a: V, _ e: V, _ w: Float) { let v = e - a; d.add(.bond, a + v * 0.5, v.len * 0.5, c, k, a: w, turn: atan2(v.y, v.x)) }
        line(q + V(6 * s, 0), q + V(0, 13), 1.8); line(q + V(-6 * s, 0), q + V(0, 13), 1.8); line(q + V(0, 13), q + V(0, 27), 2.8)
        line(q + V(0, 24), q + V(8 * s + 4, 14), 1.4); line(q + V(0, 24), q + V(-8 * s - 3, 15), 1.4)
        d.add(.ball, q + V(0, 32), 5, c, k, a: -1)
    }
    override func touch(_ at: V) { strike(at, big: false) }
}
