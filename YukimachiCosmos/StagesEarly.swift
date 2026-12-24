import Foundation

private let cx = 640.0, cy = 420.0   // 見える範囲の、少し外

// MARK: - 1 ビッグバン

/// まだ粒はない。エネルギーのかたまりが、空間ごと広がる
final class BangStage: Stage {
    private struct Clump { var at: V, vel: V, size: Double, tint: SIMD3<Float> }
    private var clumps: [Clump] = [], size = 0.0
    override var back: SIMD4<Float> { [Float(size), 0, 0, 0] }
    override var title: String { "エネルギー" }
    override var readings: [Reading] {
        let k = Sky.heat(era.clock(p))
        return [.init(label: "熱", value: (k - 24) / 8, text: Sky.heatText(k)), .init(label: "広がり", value: size / 1.4, text: "\(Int(size * 100))"), .init(label: "粒", value: 0, text: "まだない")]
    }
    override func begin() {
        for _ in 0..<150 { clumps.append(Clump(at: dice.way() * dice.unit().squareRoot() * 1.3, vel: dice.way() * dice.range(0.02, 0.12), size: dice.range(16, 60), tint: dice.chance(0.5) ? [1, 0.86, 0.60] : [0.80, 0.88, 1])) }
    }
    override func step(_ dt: Double) {
        // はじめに一気に広がり（インフレーション）、あとはゆっくり
        let g = max(0, t - 1.6)
        size = g <= 0 ? 0.012 + 0.006 * sin(t * 9) : (0.35 * (1 - exp(-g * 5)) + 0.25 * pow(g, 0.55 * cosmos.laws.expansion))
        for i in clumps.indices { clumps[i].at += clumps[i].vel * dt }
        if g > 0, t - dt <= 1.6 { cosmos.tell(.event, "空間が、一瞬で広がった") }
        if g > 0.4, dice.chance(dt * 9) { let w = dice.way(); photon(w * dice.range(0, 300) * min(1, size), dice.way(), [1, 0.92, 0.74], speed: 430, size: 34) }
        age(dt)
    }
    override func draw(_ d: inout Drawing) {
        let g = max(0, t - 1.6)
        if g > 0 { for (i, b) in clumps.enumerated() { d.add(.glow, b.at * size * 480, b.size * (0.6 + 0.6 * size), b.tint, Float(min(1, g * 2) * (0.10 + 0.07 * sin(t * 2.3 + Double(i))))) } }
        drawSparks(&d)
    }
    override func touch(_ at: V) { flash(at, 120, [1, 0.8, 0.5], 1); for _ in 0..<14 { photon(at, dice.way(), [1, 0.85, 0.6]) } }
}

// MARK: - 3 原子

/// 陽子と中性子が 7 対 1。くっつき方は決めていないが、ヘリウムは重さの約 4 分の 1 になる
final class AtomStage: Stage {
    override var table: Bool { p > 0.4 }
    private struct Nuc { var pos: V, vel: V, z: Int, n: Int, e = 0, mate = -1, glow = 0.0 }
    private struct Elec { var pos: V, vel: V }
    private var nucs: [Nuc] = [], elecs: [Elec] = [], fog = 1.0, fused = false
    override var lit: Int { 0 }
    override var back: SIMD4<Float> { [Float(fog), Float(p), 0, 0] }
    override var title: String { "粒の数" }
    override var ruler: (Double, String)? { nil }
    override var readings: [Reading] {
        let total = Double(max(1, nucs.count)), neutron = nucs.filter { $0.z == 0 }.count, whole = nucs.filter { $0.z > 0 && $0.e == $0.z }.count
        return [.init(label: "中性子", value: Double(neutron) / 18, text: "\(neutron)"), .init(label: "電子", value: Double(elecs.count) / 126, text: "\(elecs.count)"),
                .init(label: "原子", value: Double(whole) / total, text: "\(whole)"), .init(label: "透明さ", value: 1 - fog, text: "\(Int((1 - fog) * 100))")]
    }
    override func begin() {
        for i in 0..<144 { nucs.append(Nuc(pos: V(dice.range(-590, 590), dice.range(-370, 370)), vel: dice.way() * 60, z: i < 126 ? 1 : 0, n: i < 126 ? 0 : 1)) }
        for _ in 0..<126 { elecs.append(Elec(pos: V(dice.range(-600, 600), dice.range(-380, 380)), vel: dice.way() * 200)) }
    }
    private func wall(_ q: inout V, _ v: inout V) {
        if abs(q.x) > 590 { q.x = q.x > 0 ? 590 : -590; v.x = -v.x }
        if abs(q.y) > 370 { q.y = q.y > 0 ? 370 : -370; v.y = -v.y }
    }
    private func fuse(_ i: Int, _ j: Int) {
        let a = nucs[i], b = nucs[j], m = (a.pos + b.pos) * 0.5
        nucs[i] = Nuc(pos: m, vel: (a.vel + b.vel) * 0.5, z: a.z + b.z, n: a.n + b.n, glow: 1)
        nucs.remove(at: j)
        flash(m, a.z + b.z > 1 ? 90 : 50, [1, 0.72, 0.38], 0.6)
        photon(m, dice.way(), [1, 0.62, 0.42])
    }
    override func step(_ dt: Double) {
        let hot = 1 - ramp(p, 0, 0.6), speed = 28 + 170 * hot
        for i in nucs.indices {
            nucs[i].glow = max(0, nucs[i].glow - dt)
            if dice.chance(dt * 2) { nucs[i].vel = dice.way() * speed * dice.range(0.4, 1.2) / Double(nucs[i].z + nucs[i].n).squareRoot() }
            nucs[i].pos += nucs[i].vel * dt
            var a = nucs[i]; wall(&a.pos, &a.vel); nucs[i] = a
        }
        // 3 分間の核融合
        if p > 0.07, p < 0.42 {
            func pull(_ i: Int, _ ok: (Nuc) -> Bool, _ reach: Double) -> Int? {
                let a = nucs[i].pos
                guard let j = nucs.indices.filter({ $0 != i && ok(nucs[$0]) }).min(by: { (nucs[$0].pos - a).len < (nucs[$1].pos - a).len }) else { return nil }
                let v = nucs[j].pos - a
                nucs[i].vel += v.unit * 420 * dt
                return v.len < reach ? j : nil
            }
            var i = 0
            while i < nucs.count {
                let a = nucs[i]; var j: Int?
                if a.z == 0 { j = pull(i, { $0.z == 1 && $0.n == 0 }, 15) }
                else if a.z == 1, a.n == 1 { j = pull(i, { $0.z == 1 && $0.n == 1 }, 18) ?? (dice.chance(dt * 0.4) ? pull(i, { $0.z == 2 }, 26) : nil) }
                if let j { let (x, y) = (min(i, j), max(i, j)); fuse(x, y); if !fused, nucs.filter({ $0.z == 2 }).count >= 6 { fused = true; cosmos.tell(.event, "数分の核融合で、ヘリウムの芯ができた") } }
                i += 1
            }
            let all = Double(nucs.reduce(0) { $0 + $1.z + $1.n }), he = Double(nucs.filter { $0.z == 2 }.reduce(0) { $0 + $1.z + $1.n })
            cosmos.helium = he / all; cosmos.hydrogen = 1 - he / all
        }
        // 冷えると、芯が電子をつかまえる。ヘリウムのほうが先
        var k = 0
        while k < elecs.count {
            if dice.chance(dt * 4) { elecs[k].vel = dice.way() * (90 + 330 * hot) }
            var caught = false
            if p > 0.45 {
                let q = elecs[k].pos
                if let j = nucs.indices.filter({ nucs[$0].e < nucs[$0].z && (nucs[$0].z > 1 || p > 0.51) }).min(by: { (nucs[$0].pos - q).len < (nucs[$1].pos - q).len }) {
                    let v = nucs[j].pos - q
                    elecs[k].vel += v.unit * 700 * ramp(p, 0.45, 0.66) * dt
                    if v.len < 13 + 14 * ramp(p, 0.6, 0.7) {
                        nucs[j].e += 1; caught = true
                        photon(nucs[j].pos, dice.way(), nucs[j].z > 1 ? [1, 0.9, 0.6] : [1, 0.62, 0.36], life: 3, size: 30)
                        if nucs[j].e == nucs[j].z { cosmos.find(["", "H", "He", "Li"][min(3, nucs[j].z)]) }
                    }
                }
            }
            if caught { elecs.remove(at: k); continue }
            elecs[k].pos += elecs[k].vel * dt
            var e = elecs[k]; wall(&e.pos, &e.vel); elecs[k] = e
            k += 1
        }
        let goal = p < 0.45 ? 1 : Double(elecs.count) / 126, was = fog
        fog += (goal - fog) * min(1, dt * 1.5)
        if was >= 0.2, fog < 0.2 { cosmos.tell(.event, "宇宙が晴れた。光が、まっすぐ進めるようになった") }
        // 最初の分子
        if p > 0.74 {
            for i in nucs.indices where nucs[i].z == 1 && nucs[i].e == 1 {
                if nucs[i].mate >= 0 {
                    let j = nucs[i].mate, v = nucs[j].pos - nucs[i].pos
                    nucs[i].vel += v.unit * (v.len - 21) * 60 * dt; nucs[i].vel = nucs[i].vel * (1 - 1.5 * dt) + (nucs[j].vel - nucs[i].vel) * 2 * dt
                } else if i % 4 == 0, let j = nucs.indices.filter({ $0 != i && nucs[$0].z == 1 && nucs[$0].e == 1 && nucs[$0].mate < 0 }).min(by: { (nucs[$0].pos - nucs[i].pos).len < (nucs[$1].pos - nucs[i].pos).len }) {
                    let v = nucs[j].pos - nucs[i].pos
                    nucs[i].vel += v.unit * 60 * dt
                    if v.len < 26 { nucs[i].mate = j; nucs[j].mate = i; flash(nucs[i].pos, 40, [0.6, 0.85, 1]); cosmos.find("H2") }
                }
            }
        }
        age(dt)
    }
    override func draw(_ d: inout Drawing) {
        for a in nucs {
            let mass = a.z + a.n
            if a.glow > 0 { d.add(.glow, a.pos, 36, [1, 0.6, 0.3], Float(a.glow)) }
            if a.e > 0 { d.add(.shell, a.pos, a.z == 1 ? 17 : 21, El(a.z).tint, 0.95, a: Float(a.e), turn: a.pos.x * 0.01) }
            for i in 0..<mass {
                let w = mass == 1 ? V(0, 0) : V(cos(Double(i) * 2.4 + 0.5), sin(Double(i) * 2.4 + 0.5)) * (mass == 2 ? 3.4 : 4.6 * (Double(i + 1) / Double(mass)).squareRoot())
                // 陽子と中性子をまぜてならべる
                let proton = a.z == mass || (i % 2 == 0 ? i / 2 < a.z : mass - 1 - i / 2 < a.z && a.n < a.z)
                d.add(.ball, a.pos + w, mass == 1 ? 5.5 : 4.6, proton ? [1, 0.40, 0.32] : [0.56, 0.66, 0.82], 1, a: -1)
            }
        }
        for e in elecs { d.add(.glow, e.pos, 7, [0.45, 0.78, 1], 1) }
        drawSparks(&d)
    }
    override func finish() { if cosmos.hydrogen == 0 { cosmos.hydrogen = 0.75; cosmos.helium = 0.25 } }
    override func touch(_ at: V) {
        flash(at, 60, [0.7, 0.85, 1])
        guard nucs.count < 170 else { return }
        for _ in 0..<4 { let w = dice.way(); nucs.append(Nuc(pos: at, vel: w * 120, z: 1, n: 0)); elecs.append(Elec(pos: at, vel: -w * 160)) }
    }
}

// MARK: - 4 最初の星

/// ガスの粒どうしが引き合い、こみあったところに星がともる。重い星ほど早く爆発する
final class StarStage: Stage {
    private struct Gas { var pos: V, vel: V, el: El }
    private struct Sun { var pos: V, vel: V, mass: Double, age = 0.0, life: Double }
    private var gas: [Gas] = [], suns: [Sun] = [], crowd: [Int] = [], wait = 0.0, dull = false
    private(set) var blasts = 0
    /// 中性子星。二つがまわりながら近づき、ぶつかる
    private struct Dense { var pos: V, vel: V, age = 0.0 }
    private var dense: [Dense] = [], dance: (c: V, r: Double, a: Double)?, ripple = 0.0, calm = 0, crashes = 0, rays = false
    override var table: Bool { true }
    override var lit: Int { min(22, suns.count) }
    override var back: SIMD4<Float> { [Float(suns.count), Float(p), 0, 0] }
    override var title: String { "星のゆりかご" }
    override var ruler: (Double, String)? { (30, "光年") }
    override var readings: [Reading] {
        [.init(label: "ガス", value: Double(gas.count) / 520, text: "\(gas.count)"), .init(label: "星", value: Double(suns.count) / 16, text: "\(suns.count)"), .init(label: "爆発", value: Double(blasts) / 30, text: "\(blasts)"),
         .init(label: "元素", value: Double(cosmos.elements) / Double(El.count), text: "\(cosmos.elements)")]
    }
    override func begin() {
        let seeds = (0..<8).map { _ in V(dice.range(-500, 500), dice.range(-290, 290)) }
        for i in 0..<480 {
            let c = seeds[i % 8], spread = i % 3 == 0 ? 1.0 : 0.34
            var q = c + dice.way() * dice.unit().squareRoot() * 330 * spread
            if i % 3 == 0 { q = V(dice.range(-590, 590), dice.range(-370, 370)) }
            gas.append(Gas(pos: q, vel: dice.way() * 6 + (q - c).side * 0.05, el: dice.chance(0.25) ? .He : .H))
        }
    }
    override func step(_ dt: Double) {
        let n = gas.count, G = 520 * cosmos.laws.gravity
        var pull = [V](repeating: .zero, count: n)
        crowd = [Int](repeating: 0, count: n)
        gas.withUnsafeBufferPointer { g in
            for i in 0..<n {
                for j in (i + 1)..<max(n, i + 1) {
                    let v = g[j].pos - g[i].pos, r2 = v.x * v.x + v.y * v.y
                    if r2 > 26000 { continue }
                    if r2 < 600 { crowd[i] += 1; crowd[j] += 1 }
                    // 近すぎるときは、圧力でおしかえす
                    let f = G / (r2 + 700) - (r2 < 220 ? (220 - r2) * 0.007 : 0), a = v * (f / (r2 + 60).squareRoot())
                    pull[i] += a; pull[j] -= a
                }
            }
        }
        for i in 0..<n {
            for s in suns { let v = s.pos - gas[i].pos, r2 = v.x * v.x + v.y * v.y; if r2 < 40000 { pull[i] += v * (G * s.mass * 0.5 / (r2 + 900) / (r2 + 60).squareRoot()) } }
            gas[i].vel = (gas[i].vel + pull[i] * dt) * (1 - 0.22 * dt)
            gas[i].pos += gas[i].vel * dt
            if abs(gas[i].pos.x) > 620 { gas[i].vel.x = -gas[i].pos.x * 0.03 }
            if abs(gas[i].pos.y) > 400 { gas[i].vel.y = -gas[i].pos.y * 0.03 }
        }
        wait -= dt
        if wait <= 0, p > 0.09, p < 0.93, let i = crowd.indices.max(by: { crowd[$0] < crowd[$1] }), crowd[i] >= 13 {
            wait = 0.9
            let c = gas[i].pos, near = gas.indices.sorted { (gas[$0].pos - c).len < (gas[$1].pos - c).len }.prefix(min(20, crowd[i])).filter { (gas[$0].pos - c).len < 30 }
            let m = Double(near.count), v = near.reduce(V.zero) { $0 + gas[$1].vel } / max(1, m)
            suns.append(Sun(pos: c, vel: v * 0.5, mass: m, life: 17 * pow(14 / m, 1.6) * dice.range(0.7, 1.2)))
            for k in near.sorted(by: >) { gas.remove(at: k) }
            flash(c, 130, [0.7, 0.85, 1], 1.2)
            if suns.count == 1, blasts == 0 { cosmos.tell(.event, "最初の星がともった。宇宙の暗やみが終わる") }
        }
        var i = 0
        while i < suns.count {
            suns[i].age += dt; suns[i].pos += suns[i].vel * dt
            guard suns[i].age > suns[i].life else { i += 1; continue }
            // 軽めの星は爆発せず、赤くふくらんで静かに終わる
            if blasts > 0, suns[i].mass < 15 || (p > 0.45 && calm == 0) { wither(i) } else { blow(i) }
        }
        collide(dt)
        // 宇宙線が、ただよう原子にあたってくだく
        if !rays, blasts >= 2, p > 0.3, brew.isEmpty, let g = gas.filter({ $0.el.rawValue > 1 && abs($0.pos.x) < 480 && abs($0.pos.y) < 300 }).randomElement(using: &dice) {
            rays = true
            for _ in 0..<7 { let w = dice.way(); photon(g.pos - w * 260, w, [0.72, 0.62, 1], speed: 330, life: 0.8, size: 30) }
            flash(g.pos, 110, [0.72, 0.62, 1], 1)
            if cook(El.Origin.ray.members + (cosmos.found["Li"] == nil ? [.Li] : []), at: g.pos) > 0 { cosmos.tell(.event, "宇宙線が原子をくだき、ベリリウムとホウ素ができた") }
        }
        pourDrops(dt)
        if p > 0.8, blasts < 3, !dull { dull = true; cosmos.tell(.event, "星が少ない。重い元素も、わずかしかできない") }
        age(dt)
    }
    private func blow(_ i: Int) {
        let s = suns.remove(at: i)
        blasts += 1
        flash(s.pos, 420, [1, 0.94, 0.86], 1.5); wave(s.pos, 230, [0.30, 0.46, 0.66], 3.0); wave(s.pos, 140, [0.72, 0.30, 0.16], 3.6)
        for k in gas.indices { let v = gas[k].pos - s.pos, l = v.len; if l < 210 { gas[k].vel += v.unit * 95 * (1 - l / 210) } }
        let ash: [El] = [.O, .C, .O, .Si, .Fe, .N, .C, .O, .H, .He, .H]
        for k in 0..<Int(s.mass) where gas.count < 520 { gas.append(Gas(pos: s.pos, vel: dice.way() * dice.range(35, 120), el: ash[k % ash.count])) }
        let n = cook(El.Origin.nova.members, at: s.pos)
        if n > 0 { cosmos.tell(.event, "超新星。炭素や酸素、鉄など \(n) の元素が、宇宙にまかれた") }
        // 芯は中性子星になる。もっと重ければ、ブラックホール
        if s.mass < 18 || (crashes == 0 && dense.count < 2) { dense.append(Dense(pos: s.pos, vel: dice.way() * 14)) }
        if dense.count > 6 { dense.removeFirst() }
    }
    private func wither(_ i: Int) {
        let s = suns.remove(at: i)
        calm += 1
        flash(s.pos, 135, [1, 0.45, 0.24], 2.6); wave(s.pos, 90, [0.85, 0.34, 0.20], 4); wave(s.pos, 62, [0.25, 0.62, 0.62], 4.4)
        for k in 0..<Int(s.mass) / 2 where gas.count < 520 { gas.append(Gas(pos: s.pos, vel: dice.way() * dice.range(15, 45), el: [El.C, .H, .N, .He][k % 4])) }
        let n = cook(El.Origin.giant.members, at: s.pos)
        if n > 0 { cosmos.tell(.event, "年老いた赤い星が、中でゆっくり育てた \(n) の元素を手ばなした") }
    }
    /// 中性子星の組が、まわりながら落ちていく
    private func collide(_ dt: Double) {
        for k in dense.indices {
            dense[k].age += dt; dense[k].pos += dense[k].vel * dt
            if abs(dense[k].pos.x) > 540 { dense[k].vel.x = -dense[k].pos.x * 0.03 }
            if abs(dense[k].pos.y) > 330 { dense[k].vel.y = -dense[k].pos.y * 0.03 }
        }
        if var o = dance {
            // 時空のさざ波で勢いを失い、近いほど速く落ちる
            o.a += dt * (1.6 + 130 / max(9, o.r)); o.r -= dt * (9 + o.r * 0.55)
            ripple -= dt
            if ripple < 0 { ripple = 0.12 + o.r * 0.006; wave(o.c, 60 + 90 * (1 - min(1, o.r / 100)), [0.24, 0.34, 0.60], 1.5) }
            dance = o.r > 3 ? o : nil
            if dance == nil {
                crashes += 1
                flash(o.c, 480, [0.86, 0.80, 1], 1.8); wave(o.c, 260, [0.70, 0.42, 0.85], 3.4); wave(o.c, 150, [0.95, 0.66, 0.25], 3.8)
                let n = cook(El.Origin.merger.members, at: o.c)
                if n > 0 { cosmos.tell(.event, "中性子星どうしがぶつかった。金やウランなど \(n) の元素が生まれた") }
            }
        } else if crashes < 3, brew.isEmpty, p > 0.36, !dense.isEmpty {
            // のこり時間が少なければ、もともと組だった相手がいたことにする
            if dense.count == 1, p > 0.72, crashes == 0 { dense.append(Dense(pos: dense[0].pos + dice.way() * 150, vel: .zero, age: 9)) }
            var best = (0, 0, Double.infinity)
            for i in dense.indices { for j in dense.indices where j > i { let r = (dense[i].pos - dense[j].pos).len; if r < best.2 { best = (i, j, r) } } }
            if best.2 < (crashes == 0 ? .infinity : 260), dense[best.0].age > 1.5, dense[best.1].age > 1.5 {
                let v = dense[best.0].pos - dense[best.1].pos
                dance = ((dense[best.0].pos + dense[best.1].pos) * 0.5, best.2 / 2, atan2(v.y, v.x))
                dense.remove(at: best.1); dense.remove(at: best.0)
            }
        }
    }
    override func draw(_ d: inout Drawing) {
        for (i, g) in gas.enumerated() {
            let dense = Float(min(1, Double(i < crowd.count ? crowd[i] : 0) / 14)), heavy = g.el.rawValue > 1
            d.add(.glow, g.pos, 62 - 22 * Double(dense), heavy ? g.el.tint * 0.9 : [0.24 + 0.30 * dense, 0.32 + 0.16 * dense, 0.80], heavy ? 0.16 : 0.085 + 0.05 * dense)
            d.add(.glow, g.pos, heavy ? 6 : 4.5, heavy ? g.el.tint : [0.62, 0.74, 1], heavy ? 1 : 0.55)
        }
        for s in suns {
            let k = min(1, s.age * 1.5), last = ramp(s.age / s.life, 0.8, 1), hot = Float(min(1, (s.mass - 8) / 10))
            let c: SIMD3<Float> = [0.72 + 0.28 * Float(last), 0.85 - 0.25 * Float(last), 1 - 0.65 * Float(last)]
            d.add(.glow, s.pos, 95 * k, c * (0.5 + 0.3 * hot), 0.5)
            d.add(.star, s.pos, (24 + s.mass * 1.6 + 16 * last) * k, c, 1)
        }
        func pulsar(_ q: V, _ k: Double) { d.add(.glow, q, 30, [0.55, 0.70, 1], Float(0.5 * k)); d.add(.star, q, 24 + 7 * sin(t * 17), [0.75, 0.86, 1], Float(k)) }
        for n in dense { pulsar(n.pos, ramp(n.age, 0.4, 1.6)) }
        if let o = dance { let v = V(cos(o.a), sin(o.a)) * o.r; pulsar(o.c + v, 1); pulsar(o.c - v, 1) }
        drawSparks(&d)
        drawDrops(&d)
    }
    override func finish() {
        if dance != nil, crashes == 0 { cook(El.Origin.merger.members, at: .zero) }
        pourAll()
        cosmos.metals = min(1.5, max(0.25, Double(blasts + calm) * 0.055))
    }
    override func touch(_ at: V) {
        if let i = suns.indices.min(by: { (suns[$0].pos - at).len < (suns[$1].pos - at).len }), (suns[i].pos - at).len < 90 { blow(i) }
        else { for _ in 0..<16 where gas.count < 520 { gas.append(Gas(pos: at + dice.way() * dice.range(0, 24), vel: .zero, el: .H)) }; flash(at, 80, [0.4, 0.5, 1]) }
    }
}

// MARK: - 5 分子

/// 原子は、手の数だけ相手とつながる。どの分子ができるかは、出会いしだい
final class MoleculeStage: Stage {
    private struct Atom { var pos: V, vel: V, el: El, open: Int, group = 0 }
    private struct Bond { var i: Int, j: Int, order: Int, age = 0.0 }
    private var atoms: [Atom] = [], bonds: [Bond] = [], whole: Set<Int> = [], tally: [String: Int] = [:], scan = 0.0
    override var lit: Int { 9 }
    override var back: SIMD4<Float> { [Float(ramp(p, 0.68, 1)), Float(p), 0, 0] }
    override var title: String { "できた分子" }
    override var readings: [Reading] {
        let free = atoms.filter { $0.open > 0 }.count
        func n(_ k: String) -> Int { tally[k] ?? 0 }
        let rest = tally.filter { !["H2", "H2O"].contains($0.key) }.values.reduce(0, +)
        return [.init(label: "ひとり", value: Double(free) / Double(max(1, atoms.count)), text: "\(free)"), .init(label: "水素", value: Double(n("H2")) / 40, text: "\(n("H2"))"),
                .init(label: "水", value: Double(n("H2O")) / 24, text: "\(n("H2O"))"), .init(label: "ほか", value: Double(rest) / 24, text: "\(rest)")]
    }
    override func begin() {
        let m = 0.55 + 0.45 * cosmos.metals
        let count: [(El, Int)] = [(.H, 112), (.O, Int(27 * m)), (.C, Int(13 * m)), (.N, Int(8 * m)), (.Si, Int(4 * m)), (.Fe, Int(5 * m)), (.S, Int(4 * m)), (.Cl, Int(3 * m)), (.Na, Int(3 * m)), (.Mg, Int(4 * m)), (.P, Int(2 * m)), (.He, 8)]
        for (e, n) in count { for _ in 0..<n { atoms.append(Atom(pos: V(dice.range(-580, 580), dice.range(-360, 360)), vel: dice.way() * 40, el: e, open: e.hands)) } }
    }
    /// 結びつく組み合わせ
    private static func pair(_ a: El, _ b: El) -> Bool {
        // 水素は、金属のほかならだれとでも
        if a == .H || b == .H { let o = a == .H ? b : a; return o != .Na && o != .Mg }
        switch (min(a.rawValue, b.rawValue), max(a.rawValue, b.rawValue)) {
        case (El.C.rawValue, El.O.rawValue), (El.O.rawValue, El.Si.rawValue), (El.C.rawValue, El.N.rawValue), (El.Na.rawValue, El.Cl.rawValue), (El.O.rawValue, El.Mg.rawValue): return true
        default: return false
        }
    }
    private static func steals(_ e: El) -> Bool { e != .H && pair(e, .H) && e.hands > 0 }
    private func partners(_ i: Int) -> [Int] { bonds.compactMap { $0.i == i ? $0.j : $0.j == i ? $0.i : nil } }
    private func may(_ i: Int, _ j: Int) -> Bool {
        let a = atoms[i].el, b = atoms[j].el
        if a == .H || b == .H { return Self.pair(a, b) }
        let pi = partners(i), pj = partners(j)
        func heavy(_ q: [Int]) -> Int { q.filter { atoms[$0].el != .H }.count }
        switch (min(a.rawValue, b.rawValue), max(a.rawValue, b.rawValue)) {
        case (El.C.rawValue, El.O.rawValue), (El.O.rawValue, El.Si.rawValue):
            let (c, o) = a == .O ? (pj, pi) : (pi, pj); return heavy(c) < 2 && heavy(o) == 0
        case (El.C.rawValue, El.N.rawValue): return heavy(pi) == 0 && heavy(pj) == 0 && pi.count < 2 && pj.isEmpty
        case (El.Na.rawValue, El.Cl.rawValue), (El.O.rawValue, El.Mg.rawValue): return pi.isEmpty && pj.isEmpty
        case (El.O.rawValue, El.O.rawValue), (El.N.rawValue, El.N.rawValue): return pi.isEmpty && pj.isEmpty && dice.chance(0.12)
        default: return false
        }
    }
    private func tie(_ i: Int, _ j: Int) {
        bonds.append(Bond(i: i, j: j, order: 1)); atoms[i].open -= 1; atoms[j].open -= 1
        flash((atoms[i].pos + atoms[j].pos) * 0.5, 44, [0.75, 0.9, 1], 0.45)
    }
    override func step(_ dt: Double) {
        let n = atoms.count, gather = ramp(p, 0.66, 0.95)
        var push = [V](repeating: .zero, count: n), meet: [(Int, Int)] = []
        for i in 0..<n {
            for j in (i + 1)..<max(n, i + 1) {
                let v = atoms[j].pos - atoms[i].pos, r2 = v.x * v.x + v.y * v.y
                if r2 > 8100 { continue }
                let r = r2.squareRoot(), touch = (atoms[i].el.radius + atoms[j].el.radius) * 0.95, u = v / max(0.1, r), same = atoms[i].group == atoms[j].group && atoms[i].group != 0
                if r < touch, !(same && linked(i, j)) { let f = u * (touch - r) * 60; push[i] -= f; push[j] += f }
                let want = atoms[i].open > 0 && atoms[j].open > 0 && Self.pair(atoms[i].el, atoms[j].el)
                if want, !same { let f = u * 34; push[i] += f; push[j] -= f }
                if r < touch * 1.12, !same {
                    if want { meet.append((i, j)) }
                    // 重い原子は、水素分子から水素をもらう
                    else if atoms[i].open > 0, Self.steals(atoms[i].el), atoms[j].el == .H { meet.append((i, j)) }
                    else if atoms[j].open > 0, Self.steals(atoms[j].el), atoms[i].el == .H { meet.append((j, i)) }
                }
            }
        }
        for (i, j) in meet where atoms[i].open > 0 {
            if atoms[j].open > 0 { if may(i, j) { tie(i, j) } }
            else if let k = bonds.firstIndex(where: { ($0.i == j && atoms[$0.j].el == .H) || ($0.j == j && atoms[$0.i].el == .H) }), dice.chance(0.5) {
                atoms[bonds[k].i].open += 1; atoms[bonds[k].j].open += 1; bonds.remove(at: k); tie(i, j)
            }
        }
        for k in bonds.indices {
            let b = bonds[k], v = atoms[b.j].pos - atoms[b.i].pos, rest = (atoms[b.i].el.radius + atoms[b.j].el.radius) * 0.80, f = v.unit * (v.len - rest) * 130
            push[b.i] += f; push[b.j] -= f
            let slow = (atoms[b.j].vel - atoms[b.i].vel) * 4
            push[b.i] += slow; push[b.j] -= slow
            bonds[k].age += dt
            // 手があまっていれば、二重、三重につなぐ
            if bonds[k].age > 0.5, atoms[b.i].open > 0, atoms[b.j].open > 0, atoms[b.i].el != .H, atoms[b.j].el != .H { bonds[k].order += 1; bonds[k].age = 0; atoms[b.i].open -= 1; atoms[b.j].open -= 1 }
        }
        for i in 0..<n {
            if dice.chance(dt * 1.6) { atoms[i].vel += dice.way() * 58 * (1 - gather) }
            let q = atoms[i].pos
            push[i] -= q.unit * (75 * gather * cosmos.laws.gravity) - q.side * 0.10 * gather
            atoms[i].vel = (atoms[i].vel + push[i] * dt) * (1 - (0.35 + 0.6 * gather) * dt)
            let s = atoms[i].vel.len
            if s > 240 { atoms[i].vel *= 240 / s }
            atoms[i].pos += atoms[i].vel * dt
            if abs(atoms[i].pos.x) > 585 { atoms[i].vel.x = -atoms[i].vel.x * 0.8; atoms[i].pos.x = atoms[i].pos.x > 0 ? 585 : -585 }
            if abs(atoms[i].pos.y) > 365 { atoms[i].vel.y = -atoms[i].vel.y * 0.8; atoms[i].pos.y = atoms[i].pos.y > 0 ? 365 : -365 }
        }
        let was = p - dt / era.length
        if was < 0.68, p >= 0.68 { cosmos.tell(.event, "氷とちりが、重力で集まりはじめた") }
        scan -= dt
        if scan <= 0 { scan = 0.2; name() }
        age(dt)
    }
    private func linked(_ i: Int, _ j: Int) -> Bool { bonds.contains { ($0.i == i && $0.j == j) || ($0.i == j && $0.j == i) } }
    /// つながりをたどって、分子の名前をしらべる
    private func name() {
        var link = [[Int]](repeating: [], count: atoms.count)
        for b in bonds { link[b.i].append(b.j); link[b.j].append(b.i) }
        for i in atoms.indices { atoms[i].group = 0 }
        tally = [:]
        var g = 0
        for i in atoms.indices where atoms[i].group == 0 && !link[i].isEmpty {
            g += 1
            var team = [i], k = 0; atoms[i].group = g
            while k < team.count { for j in link[team[k]] where atoms[j].group == 0 { atoms[j].group = g; team.append(j) }; k += 1 }
            guard team.allSatisfy({ atoms[$0].open == 0 }) else { continue }
            var c: [El: Int] = [:]
            for a in team { c[atoms[a].el, default: 0] += 1 }
            func s(_ e: [El]) -> String { e.compactMap { x in c[x].map { x.symbol + ($0 > 1 ? "\($0)" : "") } }.joined() }
            let key = c[.C] != nil ? s([.C, .H, .N, .O]) : c[.N] != nil ? s([.N, .H]) : c[.Si] != nil ? s([.Si, .H, .O]) : s([.Na, .Mg, .P, .H, .S, .Cl, .O])
            tally[key, default: 0] += 1
            cosmos.find(key)
        }
    }
    override func draw(_ d: inout Drawing) {
        let k = ramp(p, 0.7, 1)
        if k > 0 { d.add(.glow, .zero, 330, [0.55, 0.36, 0.22], Float(k) * 0.55) }
        for b in bonds {
            let a = atoms[b.i].pos, v = atoms[b.j].pos - a
            for o in 0..<b.order { d.add(.bond, a + v * 0.5 + v.unit.side * (Double(o) - Double(b.order - 1) / 2) * 5.5, v.len * 0.5, [0.75, 0.84, 0.95], 0.8, a: 1.7, turn: atan2(v.y, v.x)) }
        }
        for a in atoms { d.add(.ball, a.pos, a.el.radius, a.el.tint, 1, a: Float(a.el.rawValue)) }
        drawSparks(&d)
    }
    override func touch(_ at: V) {
        flash(at, 70, [0.7, 0.9, 1])
        guard atoms.count < 220 else { return }
        for e in [El.O, .H, .H, .C, .H, .H] { atoms.append(Atom(pos: at + dice.way() * 26, vel: dice.way() * 50, el: e, open: e.hands)) }
    }
}
