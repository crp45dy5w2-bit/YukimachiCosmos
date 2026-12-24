import Foundation

// MARK: - 2 素粒子の誕生

/// 光から粒と反対の粒が対で生まれ、出会うと光にもどる。どの粒が生まれるかは、温度と粒の重さで決まる。
/// 冷えるとクォークが三つずつ集まって、陽子と中性子になる
final class QuarkStage: Stage {
    private struct Bit { var pos: V, vel: V, k: Int, hue = 0, anti = false, age = 0.0 }
    private struct Part { var off: V, k: Int, hue: Int }
    private struct Nuke { var pos: V, vel: V, parts: [Part], age = 0.0, turn: Double; var proton: Bool { parts.filter { $0.k == 0 }.count == 2 } }
    private var bits: [Bit] = [], nukes: [Nuke] = [], make = 0.0, told = 0
    /// 反対の粒より、わずかに多い物質。クォークは 3 色が 40 ずつ、電子は 34
    private var owe = [40, 40, 40], oweE = 34
    /// 温度（GeV）
    private var T: Double { pow(10, Sky.heat(era.clock(p)) - 13.0646) }
    private var free: Bool { T > 0.17 }
    /// その重さの粒が、いまの熱で生まれる見こみ
    private func ease(of k: Int) -> Double { let x = Quantum.all[k].mass / T; return exp(-x * x * 1.5) }

    override var back: SIMD4<Float> { [1, Float(p), 0, 0] }
    override var title: String { "粒の数" }
    override var readings: [Reading] {
        let anti = bits.filter(\.anti).count, e = bits.filter { $0.k == Quantum.e && !$0.anti }.count
        let tail: [Reading] = [.init(label: "電子", value: Double(e) / 60, text: "\(e)"), .init(label: "反物質", value: Double(anti) / 150, text: "\(anti)")]
        if nukes.isEmpty {
            let q = bits.filter { $0.k < 6 && !$0.anti }.count, heavy = bits.filter { Quantum.all[$0.k].mass > 1 }.count
            return [.init(label: "クォーク", value: Double(q) / 230, text: "\(q)"), .init(label: "重い粒", value: Double(heavy) / 120, text: "\(heavy)")] + tail
        }
        let a = nukes.filter(\.proton).count
        return [.init(label: "陽子", value: Double(a) / 40, text: "\(a)"), .init(label: "中性子", value: Double(nukes.count - a) / 40, text: "\(nukes.count - a)")] + tail
    }
    private func born(_ k: Int, _ at: V, _ way: V, hue: Int = 0, anti: Bool = false) {
        bits.append(Bit(pos: at + way * 9, vel: way * dice.range(150, 280), k: k, hue: hue, anti: anti))
        cosmos.find(Quantum.id(k), quiet: true)
    }
    private func pair(_ at: V, _ k: Int) {
        let w = dice.way(), h = Int(dice.unit() * 3) % 3
        born(k, at, w, hue: h); born(k, at, -w, hue: h, anti: true)
        flash(at, 34, [1, 0.88, 0.62], 0.4)
        // 十億にひとつの、かたより。ここでは見えるように、ずっと多くしてある
        if k < 2, owe[h] > 0, dice.chance(0.6) { owe[h] -= 1; born(k, at, w.side, hue: h) }
        if k == Quantum.e, oweE > 0, dice.chance(0.7) { oweE -= 1; born(k, at, w.side) }
    }
    private func spring(_ at: V) {
        let base: [Double] = [1.7, 1.7, 1.2, 1.1, 1.0, 1.0, 1.7, 0.7, 0.7, 0.16, 0.16, 0.16, 0, 0.5, 0.35, 0.3, 0.2]
        let odds = base.indices.map { k in (free || !(k < 6 || k == Quantum.gluon)) ? base[k] * ease(of: k) : 0 }
        // 冷えて、つくれる粒が減ると、生まれる数も減る
        let sum = odds.reduce(0, +); guard sum > 0, dice.chance(min(1, sum / 6)) else { return }
        var r = dice.unit() * sum, k = 0
        while k < odds.count - 1, r > odds[k] { r -= odds[k]; k += 1 }
        if k >= Quantum.gluon { born(k, at, dice.way()); flash(at, 30, Quantum.all[k].tint, 0.4) }
        else if Quantum.neutrino(k) { born(k, at, dice.way()) }
        else { pair(at, k) }
    }
    private func somewhere() -> V { V(dice.range(-570, 570), dice.range(-355, 355)) }
    private func light(_ at: V, _ size: Double = 24) {
        let w = dice.way(); cosmos.find(Quantum.id(Quantum.photon), quiet: true)
        photon(at, w, [1, 0.84, 0.58], life: 0.9, size: size); photon(at, -w, [1, 0.84, 0.58], life: 0.9, size: size)
    }
    override func step(_ dt: Double) {
        let warm = T, free = free, clock = era.clock(p), calm = 70 + 190 * (1 - p)
        make += dt * (p > 0.93 ? 0 : t < 4 ? 130 : 95)
        while make > 1 { make -= 1; if bits.count < 340 { spring(somewhere()) } }

        // 重い粒は、冷えるとつくれなくなり、軽い粒に変わっていく
        var i = 0
        while i < bits.count {
            bits[i].age += dt
            let k = bits[i].k, m = Quantum.all[k].mass, cold = ease(of: k) < 0.35 || (!free && k < 6)
            switch k {
            case 2...5, Quantum.mu, Quantum.tau:
                if cold, dice.chance(dt * (m > 1 ? 2.2 : 3.5)) {
                    bits[i].k = [2: dice.chance(0.5) ? 0 : 1, 3: 2, 4: 3, 5: 4, Quantum.mu: Quantum.e, Quantum.tau: Quantum.mu][k]!
                    flash(bits[i].pos, 40, Quantum.all[k].tint, 0.5); cosmos.find(Quantum.id(bits[i].k), quiet: true)
                }
            case Quantum.gluon where !free: if dice.chance(dt * 4) { bits.remove(at: i); continue }
            case Quantum.gluon...:
                if bits[i].age > 0.8, dice.chance(dt * (cold ? 4 : 0.5)) {
                    let at = bits[i].pos; flash(at, k == Quantum.gluon ? 26 : 60, Quantum.all[k].tint, 0.5)
                    bits.remove(at: i); pair(at, k == Quantum.gluon || (free && dice.chance(0.6)) ? (dice.chance(0.5) ? 0 : 1) : Quantum.e); continue
                }
            default: break
            }
            i += 1
        }

        // 粒と、反対の粒が出会うと、光になる
        var dead = Set<Int>()
        for i in bits.indices where bits[i].anti && !dead.contains(i) {
            let a = bits[i], quark = a.k < 6, cool = quark ? (free ? 0 : 1) : 1 - ease(of: a.k)
            var best = -1, near = Double.infinity
            for j in bits.indices where !bits[j].anti && !dead.contains(j) {
                let b = bits[j]
                guard quark ? b.k < 6 && b.hue == a.hue && (!free || b.k == a.k) : b.k == a.k else { continue }
                let v = b.pos - a.pos, r = v.x * v.x + v.y * v.y
                if r < near { near = r; best = j }
            }
            guard best >= 0, a.age > 0.7 else { continue }
            let v = bits[best].pos - a.pos, r = v.len
            bits[i].vel += v.unit * (150 + 1500 * cool) * dt; bits[best].vel -= v.unit * (150 + 500 * cool) * dt
            if r < 15 + 16 * cool || (p > 0.955 && r < 700 * dt * 12) { dead.insert(i); dead.insert(best); flash((a.pos + bits[best].pos) * 0.5, 46, [1, 0.93, 0.80], 0.4); light(a.pos) }
        }
        for k in dead.sorted(by: >) { bits.remove(at: k) }

        // クォークは、ひとりではいられなくなる。色のちがう三つが集まる
        if !free {
            // 数がそろうように、のこりのかたよりをここで出しきる
            for h in 0..<3 where owe[h] > 0 { for _ in 0..<owe[h] { born(dice.chance(0.5) ? 0 : 1, somewhere(), dice.way(), hue: h) }; owe[h] = 0 }
            for _ in 0..<max(1, Int(dt * 60)) { gather() }
        }
        if p > 0.8, oweE > 0 { for _ in 0..<oweE { born(Quantum.e, somewhere(), dice.way()) }; oweE = 0 }

        for i in bits.indices {
            if Quantum.neutrino(bits[i].k) {
                // 1 秒ほどで、ニュートリノは何にもぶつからなくなる
                if clock > -0.4 { bits[i].vel = bits[i].vel.unit * 620 }
            } else {
                if dice.chance(dt * 2.4) { bits[i].vel = bits[i].vel * 0.4 + dice.way() * calm * 0.8 }
                let s = bits[i].vel.len; if s > 420 { bits[i].vel *= 420 / s }
            }
            bits[i].pos += bits[i].vel * dt
            if !(Quantum.neutrino(bits[i].k) && clock > -0.4) { wall(&bits[i]) }
        }
        bits.removeAll { abs($0.pos.x) > 680 || abs($0.pos.y) > 460 }

        // 中性子は少し重いので、冷えるほど陽子に変わる。釣りあいは温度で決まり、やがて止まる
        let goal = 1 / (1 + exp(0.001293 / max(warm, 0.00072))), n = Double(nukes.filter { !$0.proton }.count)
        if n > goal * Double(nukes.count) + 0.5, dice.chance(dt * (n - goal * Double(nukes.count)) * 1.6), let k = nukes.indices.filter({ !nukes[$0].proton && nukes[$0].age > 0.8 }).randomElement(using: &dice), let d = nukes[k].parts.firstIndex(where: { $0.k == 1 }) {
            nukes[k].parts[d].k = 0; flash(nukes[k].pos, 56, [1, 0.55, 0.42], 0.6)
        }
        for i in nukes.indices {
            nukes[i].age += dt; nukes[i].turn += dt * 2.4
            let size = 10.5 - 4.5 * ramp(p, 0.86, 1)
            for k in 0..<3 { let a = nukes[i].turn + Double(k) * 2 * .pi / 3; nukes[i].parts[k].off += (V(cos(a), sin(a)) * size - nukes[i].parts[k].off) * min(1, dt * 5) }
            if dice.chance(dt * 2) { nukes[i].vel = dice.way() * (30 + 60 * (1 - p)) }
            for j in nukes.indices where j != i { let v = nukes[i].pos - nukes[j].pos, r = v.len; if r < 44 { nukes[i].vel += v.unit * (44 - r) * 9 * dt } }
            nukes[i].pos += nukes[i].vel * dt
            nukes[i].pos = V(min(570, max(-570, nukes[i].pos.x)), min(350, max(-350, nukes[i].pos.y)))
        }

        func say(_ n: Int, _ now: Bool, _ s: String) { if told < n, now { told = n; cosmos.tell(.event, s) } }
        say(1, t > 0.8, "光から、粒が生まれはじめた。クォークと電子、そして反対の粒")
        say(2, clock >= -12, "ヒッグス場がはたらき、素粒子が重さをもった")
        say(3, clock >= -9 && !bits.contains { $0.k == 5 }, "冷えて、重い粒がもう生まれなくなった")
        say(4, nukes.count >= 3, "クォークが三つずつ集まり、陽子と中性子になった")
        say(5, clock > -0.4, "ニュートリノが離れていった。もう、ほとんど何にもぶつからない")
        say(6, p > 0.93 && !bits.contains(where: \.anti), "反物質が消えた。わずかに多かった物質だけが、のこった")
        age(dt)
    }
    private func gather() {
        // 反対の粒と消えるぶんは、のこしておく
        var spare = [0, 0, 0]
        for b in bits where b.k < 6 { spare[b.hue] += b.anti ? -1 : 1 }
        guard spare.allSatisfy({ $0 > 0 }), let a = bits.indices.filter({ bits[$0].k < 2 && !bits[$0].anti && bits[$0].hue == 0 }).randomElement(using: &dice) else { return }
        var team = [a]
        for h in 1...2 {
            guard let j = bits.indices.filter({ bits[$0].k < 2 && !bits[$0].anti && bits[$0].hue == h }).min(by: { (bits[$0].pos - bits[a].pos).len < (bits[$1].pos - bits[a].pos).len }) else { return }
            team.append(j)
        }
        let far = team.map { (bits[$0].pos - bits[a].pos).len }.max()!
        guard far < 90 + 900 * ramp(p, 0.62, 0.72) else { return }
        var kinds = team.map { bits[$0].k }
        if Set(kinds).count == 1 { kinds[2] = 1 - kinds[2] }
        let c = team.reduce(V.zero) { $0 + bits[$1].pos } / 3
        nukes.append(Nuke(pos: c, vel: .zero, parts: team.enumerated().map { Part(off: bits[$1].pos - c, k: kinds[$0], hue: bits[$1].hue) }, turn: dice.range(0, 6)))
        flash(c, 80, [1, 0.72, 0.40], 0.7)
        cosmos.find(nukes.last!.proton ? "p:p" : "p:n", quiet: true)
        for k in team.sorted(by: >) { bits.remove(at: k) }
    }
    private func wall(_ b: inout Bit) {
        if abs(b.pos.x) > 590 { b.pos.x = b.pos.x > 0 ? 590 : -590; b.vel.x = -b.vel.x }
        if abs(b.pos.y) > 370 { b.pos.y = b.pos.y > 0 ? 370 : -370; b.vel.y = -b.vel.y }
    }
    override func draw(_ d: inout Drawing) {
        for n in nukes {
            let c: SIMD3<Float> = n.proton ? [1, 0.40, 0.32] : [0.50, 0.62, 0.86]
            d.add(.glow, n.pos, 46, c, 0.55)
            for k in 0..<3 {
                let a = n.pos + n.parts[k].off, v = n.pos + n.parts[(k + 1) % 3].off - a
                d.add(.bond, a + v * 0.5, v.len * 0.5, [1, 0.72, 0.55], 0.7, a: 1.5, turn: atan2(v.y, v.x))
            }
            for q in n.parts { let e = El.quantum(q.k); d.add(.ball, n.pos + q.off, 8.6 - 2.4 * ramp(p, 0.86, 1), e.tint, 1, a: Float(e.rawValue)) }
        }
        for b in bits {
            let e = El.quantum(b.k), s = e.radius * 1.22 * min(1, b.age * 6 + 0.2), k = Float(min(1, b.age * 6 + 0.3))
            if Quantum.neutrino(b.k) { d.add(.glow, b.pos, 14, e.tint, 0.4); d.add(.ball, b.pos, s, e.tint * 0.7, 0.45 * k, a: Float(e.rawValue)); continue }
            d.add(.glow, b.pos, s * 2.3, e.tint, 0.32 * k)
            // 反対の粒は、暗い玉に光る輪
            if b.anti { d.add(.ball, b.pos, s * 0.92, e.tint * 0.30, k, a: Float(e.rawValue)); d.add(.shell, b.pos, s * 1.08, e.tint, k) }
            else { d.add(.ball, b.pos, s, e.tint, k, a: Float(e.rawValue)) }
        }
        drawSparks(&d)
    }
    override func touch(_ at: V) {
        flash(at, 130, [1, 0.88, 0.62], 0.9)
        for _ in 0..<9 where bits.count < 380 { let k = free ? (dice.chance(0.5) ? 0 : 1) : Quantum.e; if free || p < 0.9 { pair(at + dice.way() * dice.range(0, 30), k) } else { light(at) } }
    }
}
