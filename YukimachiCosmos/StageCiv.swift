import Foundation

// MARK: - 11〜19 文明

/// 地図の上の、文明の章。町は川のそばから広がり、道と船でつながり、あらそい、灯りを増やし、そして消えていく。
/// 国も町も、毎回つくられる架空のもの
final class CivStage: Stage {
    private var w: World { cosmos.world! }
    private var told = 0, over = false, wait = 0.0, tech = 0.0
    // 旅をする人たち、軍、飛んでいくもの
    private struct Band { var pos: V, way: V }
    private struct Force { var pos: V, to: Int, nation: Int, air: Bool }
    private struct Flight { let from: V, to: V, tint: SIMD3<Float>, time: Double, rise: Double; var age = 0.0, hit = -1 }
    private var bands: [Band] = [], forces: [Force] = [], flights: [Flight] = [], truce = 0.0
    // 核兵器
    private var arms = [0.0, 0.0], tested = false, dropped = false, alarm = 0.0
    // 人工知能
    private var brain: Brain?, map: [(at: V, x: [Float], land: Bool)] = [], view: [Float] = [], look = 0.0, study = 1.0
    private var mind = 1.0, ball: [V3] = [], net: [(Int, Int)] = [], built = 0
    private struct V3 { var x, y, z: Double }
    // 超兵器
    private var grams = 0.0, blown = 0, last = -1, relit = 0
    // 分かれ道
    private struct Ship { var pos: V, way: V, age = 0.0 }
    private var ships: [Ship] = [], sent = 0
    /// 進化のほうの第19章
    private var bloom: Bool { era == .fall && cosmos.fate == true }
    private var dark: Bool { era == .fall && !bloom }
    private var faith: Reading { .init(label: "信頼", value: cosmos.trust, text: "\(Int(cosmos.trust * 100))") }

    override var table: Bool { era == .rebuild && p > 0.25 }
    override var lit: Int {
        guard let w = cosmos.world else { return 10 }
        if dark, p > 0.30 { return max(1, min(26, w.alive.count / 2)) }
        return era == .dawn ? 8 + w.alive.count / 2 : min(28, 8 + w.alive.filter { w.towns[$0].hurt < 0.5 }.count / 2)
    }
    override var back: SIMD4<Float> { [Float(cosmos.world?.electric ?? 0), Float(p), 0, 0] }
    override var more: SIMD4<Float> { guard let w = cosmos.world else { return .zero }; return [Float(w.winter), Float(w.dust), Float(w.wild), Float(w.glass)] }

    private func crowd(_ n: Double) -> String { n >= 1 ? String(format: n < 10 ? "%.1f億" : "%.0f億", n) : n >= 0.0001 ? "\(Int((n * 10000).rounded()).formatted())万" : "すこし" }
    override var title: String {
        switch era {
        case .dawn: "川のそばの人"
        case .rise: "つながる町"
        case .war: "あらそい"
        case .nuclear: "おそれの釣りあい"
        case .rebuild: "もどる灯り"
        case .mind: "学ぶ機械"
        case .singular: "ふくらむ知能"
        case .weapon: "二つの知能"
        default: bloom ? "広がる灯り" : "のこっているもの"
        }
    }
    override var readings: [Reading] {
        guard let w = cosmos.world else { return [] }
        let n = w.people, folk = Reading(label: "人口", value: pow(n / 90, 0.45), text: crowd(n)), town = Reading(label: "町", value: Double(w.alive.count) / 60, text: "\(w.alive.count)")
        switch era {
        case .dawn: return [folk, town, .init(label: "国", value: Double(w.nations) / 5, text: "\(w.nations)"), .init(label: "旅の群れ", value: Double(bands.count) / 26, text: "\(bands.count)")]
        case .rise: return [folk, town, .init(label: "道と航路", value: Double(w.roads.count) / 130, text: "\(w.roads.count)"), .init(label: "技術", value: tech, text: "\(Int(tech * 100))")]
        case .war: return [faith, .init(label: "軍", value: Double(forces.count) / 40, text: "\(forces.count)"), .init(label: "こわれた町", value: Double(w.towns.filter { $0.hurt > 0.45 }.count) / 40, text: "\(w.towns.filter { $0.hurt > 0.45 }.count)"), .init(label: "もどらぬ人", value: w.lost / 2, text: crowd(w.lost))]
        case .nuclear: return [faith, .init(label: "西の核", value: arms[0] / 40000, text: Int(arms[0]).formatted()), .init(label: "東の核", value: arms[1] / 40000, text: Int(arms[1]).formatted()), .init(label: "緊張", value: tension, text: "\(Int(tension * 100))")]
        case .rebuild: return [folk, faith, .init(label: "つながり", value: ramp(p, 0.4, 1), text: "\(Int(ramp(p, 0.4, 1) * 100))"), .init(label: "元素", value: Double(cosmos.elements) / 118, text: "\(cosmos.elements)")]
        case .mind: return [folk, .init(label: "正解", value: max(0, (score - 0.5) * 2), text: "\(Int(score * 100))%"), .init(label: "学んだ数", value: ramp(p, 0, 1), text: Int(lessons).formatted()), faith]
        case .singular: return [folk, .init(label: "知能", value: log10(mind) / 9, text: "×" + big(mind)), .init(label: "倍になる時間", value: 1 - ramp(p, 0, 0.9), text: pace), faith]
        case .weapon: return [folk, .init(label: "知能", value: 1, text: "はかれない"), .init(label: "反物質", value: grams / 900, text: "\(Int(grams)) g"), faith]
        default: return bloom ? [folk, town, .init(label: "船", value: Double(sent) / 80, text: "\(sent)"), .init(label: "森", value: w.wild, text: "\(Int(w.wild * 100))")] : [folk, town, .init(label: "ちり", value: w.dust, text: "\(Int(w.dust * 100))"), .init(label: "森", value: w.wild, text: "\(Int(w.wild * 100))")]
        }
    }
    private var tension: Double { min(1, (arms[0] + arms[1]) / 70000 + 0.15 * (dropped ? 1 : 0) + 0.4 * alarm) }
    private var score: Double { Double(brain?.score ?? 0.5) }
    private var lessons = 0.0
    private func big(_ n: Double) -> String { n < 10 ? String(format: "%.1f", n) : n < 1e4 ? "\(Int(n))" : n < 1e8 ? "\(Int(n / 1e4))万" : "\(Int(min(n, 9.99e11) / 1e8))億" }
    private var pace: String { let y = 14 * pow(max(0, 1 - p / 0.9), 1.3); return y > 1 ? String(format: "%.0f年", y) : y > 0.09 ? "\(Int(y * 12))か月" : y > 0.004 ? "\(Int(y * 365))日" : "一瞬" }
    private func say(_ n: Int, _ now: Bool, _ s: @autoclosure () -> String) { if told < n, now { told = n; cosmos.tell(.event, s()) } }

    // MARK: はじまりと終わり

    override func begin() {
        switch era {
        case .dawn: for _ in 0..<26 { if let s = w.spots.randomElement(using: &dice) { bands.append(Band(pos: s.pos + dice.way() * 30, way: dice.way())) } }
        case .rise: tech = 0.08
        case .mind:
            brain = Brain(dice: &dice)
            for j in 0..<27 { for i in 0..<43 { let q = V(-588 + Double(i) * 28, -364 + Double(j) * 28); map.append((q, Brain.features(q), w.land(q))) } }
            view = map.map { _ in 0.5 }
        case .singular, .weapon, .fall: if era != .singular { mind = 1e12 }; weave(era == .singular ? 6 : 162)
        default: break
        }
    }
    override func finish() {
        guard !over else { return }
        over = true; pourAll()
        if era == .war { w.lost = 0 }
        w.done = era.rawValue
    }
    /// 球の上に点をならべ、近いものどうしをつなぐ
    private func weave(_ n: Int) {
        built = n
        ball = (0..<n).map { i in let y = 1 - 2 * (Double(i) + 0.5) / Double(n), r = (1 - y * y).squareRoot(), a = Double(i) * 2.399963; return V3(x: cos(a) * r, y: y, z: sin(a) * r) }
        net = []
        for i in 0..<n {
            let near = (0..<n).filter { $0 != i }.sorted { far(i, $0) < far(i, $1) }.prefix(n > 100 ? 4 : 5)
            for j in near where i < j { net.append((i, j)) }
        }
    }
    private func far(_ i: Int, _ j: Int) -> Double { let a = ball[i], b = ball[j]; return (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z) }

    // MARK: 進める

    override func step(_ dt: Double) {
        defer { age(dt) }
        // 章がかわったら、舞台はつぎの章が動かす
        guard !over else { return }
        wait -= dt
        for i in flights.indices { flights[i].age += dt }
        for f in flights where f.age >= f.time && f.hit >= 0 { land(f) }
        flights.removeAll { $0.age >= $0.time }
        switch era {
        case .dawn: dawn(dt)
        case .rise: rise(dt)
        case .war: war(dt)
        case .nuclear: nuclear(dt)
        case .rebuild: rebuild(dt)
        case .mind: learn(dt)
        case .singular: singular(dt)
        case .weapon: weapon(dt)
        default: if bloom { flower(dt) } else { fall(dt) }
        }
        pourDrops(dt, every: 0.35, speed: 60...130)
    }
    private func to(_ v: inout Double, _ goal: Double, _ rate: Double, _ dt: Double) { v += (goal - v) * min(1, dt * rate) }

    private func dawn(_ dt: Double) {
        w.grow(dt, total: 0.04 + 0.7 * p * p, rate: 1.1); w.wild = 1 - 0.12 * p
        for i in bands.indices {
            if dice.chance(dt * 0.6) { bands[i].way = dice.way() }
            let q = bands[i].pos + bands[i].way * 16 * dt
            if w.height(q) > 0.515, abs(q.x) < 570, abs(q.y) < 350 { bands[i].pos = q } else { bands[i].way = dice.way() }
        }
        if p > 0.2, w.towns.count < 5, wait < 0 {
            wait = 1.1
            // 文明は、ゆたかな川のそばに、はなれて生まれる
            if let s = w.spots.indices.first(where: { i in !w.towns.contains { ($0.pos - w.spots[i].pos).len < 235 } }) ?? w.spots.indices.first(where: { i in !w.towns.contains { $0.spot == i } }) { let k = w.open(s, nation: w.towns.count, dice: &dice); settle(k) }
        } else if p > 0.42, w.towns.count < 17, wait < 0 { wait = 0.95; if let k = w.spread(reach: 190, dice: &dice) { settle(k) } }
        say(1, t > 1, "人は火をかこみ、群れで旅をしていた")
        say(2, !w.towns.isEmpty, "川のそばに種をまき、住みはじめた")
        say(3, p > 0.44, "村が町になった。はじめて、王があらわれた")
        say(4, p > 0.68, "文字が生まれた。できごとが、のこるようになった")
        say(5, p > 0.88, "\(w.nations) つの国ができた")
    }
    private func settle(_ k: Int) {
        let q = w.towns[k].pos
        flash(q, 60, [1, 0.72, 0.38], 0.9)
        if let i = bands.indices.min(by: { (bands[$0].pos - q).len < (bands[$1].pos - q).len }) { bands.remove(at: i) }
    }
    private func rise(_ dt: Double) {
        w.grow(dt, total: 0.8 + 18 * pow(tech, 1.8), rate: 1)
        // 知識は、つながりが多いほど速く増える
        tech = min(1, max(ramp(p, 0, 1.02) * 0.92, tech + dt * 0.010 * (1 + Double(w.roads.count) / 60)))
        to(&w.electric, ramp(p, 0.84, 1), 3, dt); w.wild = 0.88 - 0.38 * tech
        if wait < 0, w.towns.count < 54, let k = w.spread(reach: 150 + 420 * tech, dice: &dice) { wait = 0.62; settle(k) }
        if dice.chance(dt * 3.2) { link(180 + 160 * tech) }
        let ship = w.roads.contains(where: \.sea)
        say(1, p > 0.10, "道が、町と町をつないだ")
        say(2, ship && p > 0.26, "帆の船が、海をわたった")
        say(3, tech > 0.46 && p > 0.42, "印刷の本が、知識を遠くへはこんだ")
        say(4, tech > 0.66 && p > 0.62, "蒸気の機械がうごきだした。人が、町へ集まる")
        say(5, w.electric > 0.3, "町に、電気の灯りがともった")
    }
    private func link(_ reach: Double) {
        let a = w.alive; guard a.count > 2 else { return }
        let i = a[Int(dice.unit() * Double(a.count))]
        let mine = Set(w.roads.flatMap { $0.a == i ? [$0.b] : $0.b == i ? [$0.a] : [] })
        guard mine.count < 6, let j = a.filter({ $0 != i && !mine.contains($0) }).min(by: { (w.towns[$0].pos - w.towns[i].pos).len < (w.towns[$1].pos - w.towns[i].pos).len }), (w.towns[j].pos - w.towns[i].pos).len < reach else { return }
        w.join(i, j)
    }
    private func hurt(_ i: Int, _ k: Double) {
        let n = w.towns[i].people * k * 0.32
        w.towns[i].people -= n; w.lost += n; w.towns[i].hurt = min(1, w.towns[i].hurt + k)
    }
    private func war(_ dt: Double) {
        w.grow(dt, total: 20, rate: 0.25)
        truce = max(0, truce - dt)
        let heat = ramp(p, 0.04, 0.3) * (1 - ramp(p, 0.86, 0.92))
        if truce == 0, dice.chance(dt * 9 * heat), let i = w.alive.randomElement(using: &dice) {
            // いちばん近い、相手の陣営の町へ
            let me = w.towns[i], air = p > 0.5 && dice.chance(0.55)
            if let j = w.alive.filter({ World.side(w.towns[$0].nation) != World.side(me.nation) }).min(by: { (w.towns[$0].pos - me.pos).len < (w.towns[$1].pos - me.pos).len }), (w.towns[j].pos - me.pos).len < (air ? 520 : 200 + 160 * p) { forces.append(Force(pos: me.pos, to: j, nation: me.nation, air: air)) }
        }
        var dead = Set<Int>()
        for i in forces.indices {
            let v = w.towns[forces[i].to].pos - forces[i].pos
            forces[i].pos += v.unit * (forces[i].air ? 120 : 46) * dt
            if v.len < 8 {
                dead.insert(i); let k = forces[i].to
                flash(w.towns[k].pos + dice.way() * 6, 58, [1, 0.52, 0.24], 0.7); hurt(k, forces[i].air ? 0.30 : 0.22)
                if !forces[i].air, w.towns[k].hurt > 0.5, dice.chance(0.35) { w.towns[k].nation = forces[i].nation }
            }
        }
        for i in forces.indices where !dead.contains(i) { for j in forces.indices where j > i && !dead.contains(j) && World.side(forces[i].nation) != World.side(forces[j].nation) && (forces[i].pos - forces[j].pos).len < 9 { dead.insert(i); dead.insert(j); flash(forces[i].pos, 34, [1, 0.62, 0.35], 0.5); w.lost += 0.004 } }
        for i in dead.sorted(by: >) { forces.remove(at: i) }
        if p > 0.92 { forces = [] }
        w.electric = 1 - 0.45 * heat
        say(1, p > 0.05, "国ざかいで、あらそいがはじまった")
        say(2, p > 0.32, "あらそいが、世界中に広がった")
        say(3, p > 0.55, "空からも、町がこわされていく")
        say(4, p > 0.92, "戦いが終わった。\(crowd(w.lost))人が、もどらなかった")
    }
    private func nuclear(_ dt: Double) {
        w.grow(dt, total: 34, rate: 0.35); to(&w.electric, 0.95, 1, dt)
        for i in w.towns.indices where !w.towns[i].gone { w.towns[i].hurt = max(0, w.towns[i].hurt - dt * 0.012) }
        if !tested, p > 0.12 {
            tested = true
            // だれも住んでいない土地で、ためす
            var best = V(0, 0), room = 0.0
            for _ in 0..<500 { let q = V(dice.range(-470, 470), dice.range(-280, 280)); if w.land(q) { let r = w.towns.map { ($0.pos - q).len }.min() ?? 0; if r > room { room = r; best = q } } }
            burst(best, 330); w.scars.append(.init(pos: best, r: 26))
            cosmos.tell(.event, "人が、原子の芯をわった。太陽の火に似た光が、地上で光った")
        }
        if !dropped, p > 0.30 {
            dropped = true
            let a = w.alive.sorted { w.towns[$0].people > w.towns[$1].people }, k = a[a.count / 3]
            flights.append(Flight(from: w.towns[k].pos + V(300, 190), to: w.towns[k].pos, tint: [0.9, 0.9, 1], time: 2.6, rise: 0, hit: k))
        }
        // 相手がもつほど、こちらも増やす（リチャードソンの軍備競争の式）
        if p > 0.36 {
            let calm = ramp(p, 0.76, 0.86), old = arms
            for s in 0...1 { arms[s] = max(0, old[s] + dt * (([430, 40][s] + [0.22, 0.46][s] * old[1 - s]) * (1 - old[s] / [32000, 42000][s]) * (1 - calm) - 0.34 * calm * max(0, old[s] - 2400))) }
        }
        let was = alarm
        alarm = p > 0.70 && p < 0.76 ? 1 : max(0, alarm - dt * 0.5)
        if was == 0, alarm > 0 { cosmos.tell(.event, "まちがいの警報が鳴った。だれも、ボタンを押さなかった") }
        say(1, p > 0.42, "相手がつくれば、こちらもつくる。だれも止まれない")
        say(2, p > 0.80, "減らす約束がむすばれた。けれど、なくなりはしなかった")
    }
    private func burst(_ at: V, _ size: Double) {
        flash(at, size * 1.5, [1, 0.94, 0.84], 1.8); wave(at, size * 0.55, [1, 0.78, 0.52], 2.4); wave(at, size * 0.28, [1, 0.46, 0.22], 3)
        for k in 0..<6 { sparks.append(Spark(pos: at + V(0, Double(k) * 7), vel: V(dice.range(-4, 4), 9 + Double(k) * 3), size: 16 + Double(k) * 3, grow: 30, tint: [0.42, 0.24, 0.15], kind: .glow, life: 5)) }
    }
    private func land(_ f: Flight) {
        guard !w.towns[f.hit].gone else { return }
        if era == .nuclear {
            burst(f.to, 300); w.lost += w.towns[f.hit].people; w.towns[f.hit].gone = true; w.towns[f.hit].hurt = 1; w.scars.append(.init(pos: f.to, r: 24))
            cosmos.tell(.event, "ひとつの町が、一瞬で消えた。もう、だれもつかわないと誓った")
        } else {
            let last = w.alive.count == 1
            flash(f.to, 170, [0.95, 0.84, 1], 1.1); wave(f.to, 90, [0.78, 0.50, 1], 1.8)
            if !last { w.towns[f.hit].gone = true; w.towns[f.hit].hurt = 1; w.scars.append(.init(pos: f.to, r: dice.range(20, 34))) }
        }
    }
    private func rebuild(_ dt: Double) {
        w.grow(dt, total: 40 + 48 * p, rate: 0.6); to(&w.electric, 1, 1, dt); w.wild = 0.50 - 0.16 * p
        for i in w.towns.indices { w.towns[i].hurt = max(0, w.towns[i].hurt - dt * 0.07); if w.towns[i].gone, p > 0.12 + Double(i % 5) * 0.03 { w.towns[i].gone = false; w.towns[i].people = 0.02; w.towns[i].hurt = 0.6; flash(w.towns[i].pos, 80, [1, 0.8, 0.5], 1.2) } }
        if dice.chance(dt * 2) { link(320) }
        if dice.chance(dt * (2 + 9 * p)) { fly() }
        if p > 0.24, last < 0, let k = w.alive.max(by: { w.towns[$0].people < w.towns[$1].people }) {
            last = k
            let n = cook(El.Origin.lab.members, at: w.towns[k].pos)
            if n > 0 { cosmos.tell(.event, "研究所で原子をぶつけ、自然にはのこらない \(n) の元素をつくった") }
        }
        if p > 0.56, relit == 0 {
            relit = 1
            let q = w.towns[max(0, last)].pos
            for k in 0..<30 { sparks.append(Spark(pos: q + V(Double(k) * 4, Double(k * k) * 0.35), vel: V(60, 130), size: 12, grow: 4, tint: [1, 0.78, 0.5], kind: .glow, life: 1.2 + Double(k) * 0.09)) }
            cosmos.tell(.event, "人が、月まで行って帰ってきた")
        }
        say(1, p > 0.05, "こわれた町に、人がもどってきた")
        say(2, p > 0.74, "見えない線が、すべての町をつないだ")
    }
    private func fly() {
        guard let a = w.alive.randomElement(using: &dice), let b = w.alive.randomElement(using: &dice), a != b else { return }
        let v = (w.towns[b].pos - w.towns[a].pos).len
        flights.append(Flight(from: w.towns[a].pos, to: w.towns[b].pos, tint: [0.80, 0.90, 1], time: 1 + v / 150, rise: v * 0.16))
    }
    private func learn(_ dt: Double) {
        w.grow(dt, total: 88, rate: 0.5); to(&w.electric, 1, 1, dt); w.wild = 0.34
        if dice.chance(dt * 9) { fly() }
        study = max(1, study - dt * 0.8)
        // 地図のどこか一点を見て、陸か海かをあて、まちがえたら直す
        if p > 0.08 {
            let n = Int((dt * 1500 * study).rounded())
            for _ in 0..<n { let q = V(dice.range(-600, 600), dice.range(-380, 380)); brain!.learn(Brain.features(q), w.land(q) ? 1 : 0, rate: Float(0.014 * (1 - 0.8 * p))) }
            lessons += Double(n)
        }
        look -= dt
        if look < 0 { look = 0.2; for i in map.indices { view[i] = brain!.guess(map[i].x) } }
        say(1, p > 0.08, "機械が、まちがいから学びはじめた。いまは、海と陸の見わけ方")
        say(2, score > 0.80 && p > 0.30, "正解が 8 割をこえた。だれも、答え方は教えていない")
        say(3, p > 0.60, "ことばを話しはじめた。人が、機械に相談するようになった")
        say(4, p > 0.88, "人の仕事の半分を、機械がうけもった")
    }
    private func singular(_ dt: Double) {
        w.grow(dt, total: 90, rate: 0.4); w.electric = 1; to(&w.glass, ramp(p, 0.25, 0.9), 2, dt); w.wild = 0.34 + 0.2 * p
        // 賢いほど、つぎを速くつくれる。だから、ある時刻にむかって一気にふくらむ
        mind = min(1e12, 1 / pow(max(1e-4, 1 - p / 0.9), 3))
        let want = [6, 12, 24, 42, 72, 110, 162][min(6, Int(log10(mind) * 1.15))]
        if want > built { weave(want); wave(Self.heart, 190, [0.50, 0.86, 1], 1.8); flash(Self.heart, 220, [0.6, 0.9, 1], 1) }
        if dice.chance(dt * 9) { fly() }
        say(1, p > 0.06, "人工知能が、自分より賢い人工知能をつくった")
        say(2, mind > 12, "倍になる時間が、どんどん短くなる")
        say(3, mind > 400, "人にはもう、しくみがわからない")
        say(4, p > 0.90, "シンギュラリティ。この先は、だれにも予想できない")
    }
    static let heart = V(0, 40)
    private func hearts() -> [V] { let k = era == .weapon ? ramp(p, 0.08, 0.30) : bloom ? 1 - ramp(p, 0.24, 0.42) : era == .fall ? 1 : 0; return k == 0 ? [Self.heart] : [Self.heart + V(-300 * k, 0), Self.heart + V(300 * k, 0)] }
    private func weapon(_ dt: Double) {
        w.grow(dt, total: 90, rate: 0.4); w.electric = 1; w.glass = 1; w.wild = 0.54
        grams = 900 * pow(ramp(p, 0.30, 1), 1.6)
        if dice.chance(dt * 6) { fly() }
        if p > 0.60, blown == 0 {
            blown = 1
            var best = V(0, -200), room = 0.0
            for _ in 0..<600 { let q = V(dice.range(-430, 430), dice.range(-290, 220)); if w.height(q) < 0.46 { let r = w.towns.map { ($0.pos - q).len }.min() ?? 0; if r > room { room = r; best = q } } }
            trial(best)
            cosmos.tell(.event, "海の上でためした。海が、まるく消えた")
        }
        say(1, p > 0.10, "知能が、二つにわかれた。たがいを、信じられなくなった")
        say(2, p > 0.34, "宇宙のはじめに消えた反物質を、つくりはじめた")
        say(3, p > 0.84, "ひとかけらで、町がひとつ消える。それが、\(Int(grams)) グラム")
        say(4, p > 0.94 && cosmos.wish == .drift, "この先は、まだ決まっていない。信頼は \(Int(cosmos.trust * 100))")
    }
    private func trial(_ q: V) {
        flash(q, 760, [0.86, 0.76, 1], 2.4); wave(q, 330, [0.70, 0.52, 1], 3); wave(q, 200, [0.94, 0.80, 1], 3.6)
        for _ in 0..<40 { sparks.append(Spark(pos: q + dice.way() * dice.range(0, 60), vel: dice.way() * dice.range(5, 40), size: 24, grow: 60, tint: [0.18, 0.20, 0.25], kind: .glow, life: 5)) }
        w.scars.append(.init(pos: q, r: 58))
    }
    /// 進化のほう。崩壊とおなじ、しずかな朝からはじまる
    private func flower(_ dt: Double) {
        w.grow(dt, total: 90, rate: 0.3); w.electric = 1; w.glass = 1; w.dust = 0; w.winter = 0
        w.wild = 0.54 + 0.46 * ramp(p, 0.40, 0.75)
        if p < 0.40, dice.chance(dt * 6) { fly() }
        if p > 0.12, p < 0.42, wait < 0 { wait = 0.55 - 0.35 * ramp(p, 0.12, 0.30); talk(dice.chance(0.5)) }
        if p > 0.40, built == 162, relit == 0 { relit = 1; flash(Self.heart, 420, [1, 0.94, 0.82], 2); wave(Self.heart, 360, [1, 0.90, 0.72], 3) }
        if p > 0.54, dice.chance(dt * (1 + 5 * ramp(p, 0.54, 0.8))) { launch() }
        for i in ships.indices { ships[i].age += dt; ships[i].pos += ships[i].way * (14 + 90 * ships[i].age) * dt }
        ships.removeAll { abs($0.pos.x) > 800 || abs($0.pos.y) > 560 }
        say(1, p > 0.02, "しずかな朝だった")
        say(2, p > 0.13, "ひとつの問いが送られた。どちらが先だったのかは、わからない")
        say(3, p > 0.40, "二つの知能が、たがいを信じることにした")
        say(4, p > 0.54, "反物質は、兵器ではなく、船の火になった")
        say(5, p > 0.72, "町のまわりに、森がもどってきた")
        say(6, p > 0.90, "となりの星から、はじめての返事がとどいた")
    }
    /// 二つの知能のあいだを、ことばが行き来する
    private func talk(_ left: Bool) {
        let h = hearts(), a = left ? h[0] : h[h.count - 1], b = left ? h[h.count - 1] : h[0], v = b - a
        guard v.len > 60 else { return }
        for k in -1...1 { photon(a + V(0, Double(k) * 14), v.unit, left ? [1, 0.74, 0.42] : [0.52, 0.84, 1], speed: 300, life: v.len / 300, size: 24) }
    }
    private func launch(from at: V? = nil) {
        guard let k = w.alive.randomElement(using: &dice) else { return }
        let q = at ?? w.towns[k].pos
        ships.append(Ship(pos: q, way: (q - Self.heart + dice.way() * 120).unit)); sent += 1; flash(q, 46, [1, 0.88, 0.66], 0.7)
    }
    private func fall(_ dt: Double) {
        w.grow(dt, total: p < 0.3 ? 90 : 0.002, rate: p < 0.3 ? 0.3 : 0.8)
        let a = w.alive
        // どこかで一つが放たれ、のこりが答える
        if p > 0.10, p < 0.40, a.count > 1, wait < 0 {
            let q = ramp(p, 0.10, 0.18); wait = p < 0.14 ? 2.2 : 0.42 - 0.26 * q
            let aimed = Set(flights.map(\.hit)), pool = a.filter { !aimed.contains($0) }
            if pool.count > 1, let k = pool.randomElement(using: &dice), let s = a.filter({ World.side(w.towns[$0].nation) != World.side(w.towns[k].nation) }).randomElement(using: &dice) ?? a.first {
                let f = w.towns[s].pos, v = (w.towns[k].pos - f).len
                flights.append(Flight(from: f, to: w.towns[k].pos, tint: [0.86, 0.68, 1], time: 1.6, rise: 40 + v * 0.22, hit: k))
            }
        }
        // のこった町も、ちりの冬をこせない
        if p > 0.40, a.count > 1, wait < 0 { wait = 0.18; if let k = a.randomElement(using: &dice) { w.towns[k].gone = true; w.towns[k].hurt = 1 } }
        w.electric = 1 - ramp(p, 0.14, 0.36); to(&w.glass, 1 - ramp(p, 0.2, 0.4), 2, dt)
        w.dust = ramp(p, 0.20, 0.40) * (1 - ramp(p, 0.58, 0.78)); w.winter = ramp(p, 0.36, 0.50) * (1 - ramp(p, 0.64, 0.84))
        w.wild = p < 0.4 ? 0.54 - 0.5 * ramp(p, 0.25, 0.4) : 0.04 + 0.96 * ramp(p, 0.66, 0.97)
        if relit > 0, p > 0.5 { let k = relit % w.towns.count; w.towns[k].gone = false; w.towns[k].people = 0.0002; w.towns[k].hurt = 0.4; relit = 0 }
        say(1, p > 0.02, "しずかな朝だった")
        say(2, p > 0.13, "ひとつの光が放たれた。どちらが先だったのかは、わからない")
        say(3, p > 0.38, "空がちりにおおわれ、夏が来なくなった")
        say(4, p > 0.70, "だれもいない町を、森がかくしていく")
        say(5, p > 0.90, "どこかの雪の町に、ひとつだけ灯りがのこった")
    }

    // MARK: 描く

    override func draw(_ d: inout Drawing) {
        guard let w = cosmos.world else { return }
        for s in w.scars {
            let k = Float(max(0.12, 1 - s.age / 70))
            d.add(.crater, s.pos, s.r * 1.5, [0.02, 0.02, 0.03], 0.85 * Float(min(1, s.age * 2)) * k); d.add(.glow, s.pos, s.r * 1.5, [1, 0.36, 0.14], Float(0.7 * exp(-s.age / 7)))
        }
        let live = Float(w.electric), night: SIMD3<Float> = [1, 0.60, 0.26], day: SIMD3<Float> = [1, 0.84, 0.58], ice: SIMD3<Float> = [0.60, 0.90, 1]
        let lamp = (night + (day - night) * live) * Float(1 - w.glass) + ice * Float(w.glass)
        for r in w.roads {
            let a = w.towns[r.a], b = w.towns[r.b]; guard !a.gone, !b.gone else { continue }
            let v = b.pos - a.pos, k = min(1, r.age * 0.7), good = Float(1 - max(a.hurt, b.hurt))
            let c: SIMD3<Float> = r.sea ? [0.36, 0.58, 0.80] : lamp * 0.75
            d.add(.bond, a.pos + v * 0.5 * k, v.len * 0.5 * k, c, (r.sea ? 0.13 : 0.17 + 0.20 * live) * good * (dark && p > 0.3 ? 0.4 : 1), a: 1.0, turn: atan2(v.y, v.x))
            // 荷馬車、船、汽車
            if k >= 1 { let u = (t * (r.sea ? 14 : 12 + 26 * w.electric) / v.len + Double(r.a) * 0.37).truncatingRemainder(dividingBy: 2); d.add(.glow, a.pos + v * (u < 1 ? u : 2 - u), 4.6, r.sea ? [0.80, 0.92, 1] : lamp, 0.75 * good) }
        }
        for (n, x) in w.towns.enumerated() {
            let grown = min(1, x.age * 0.8), power = x.gone ? 0 : pow(x.people * 12, 0.42), s = 5 + 7.5 * power, flick = w.electric < 0.5 ? 0.85 + 0.15 * sin(t * 9 + Double(n)) : 1
            if x.hurt > 0.15 { d.add(.crater, x.pos, 12 + s * 0.7, [0.05, 0.045, 0.05], Float(0.65 * x.hurt * (1 - 0.75 * w.wild * (era == .fall ? 1 : 0)))) }
            guard !x.gone else { continue }
            let bright = Float(grown * flick * (1 - 0.72 * x.hurt)) * (dark && p > 0.40 ? (n == w.alive.first ? 1 : 0.35) : 1)
            d.add(.glow, x.pos, s * 2.5, lamp, 0.20 * bright)
            if era == .dawn || era == .rise || era == .war { d.add(.glow, x.pos, s * 2.6 + 26, World.flags[x.nation % 5] * SIMD3(0.8, 0.7, 0.8), (era == .war ? 0.24 : 0.12) * bright) }
            else if era == .nuclear { d.add(.glow, x.pos, s * 2.4 + 22, World.side(x.nation) == 0 ? [1, 0.46, 0.22] : [0.26, 0.56, 1], 0.17 * bright) }
            var z = Dice(state: x.seed)
            let count = min(26, 2 + Int(s * 0.95))
            for k in 0..<count {
                // はじめはばらばら、知能の時代には六角にならぶ
                let a = z.range(0, 6.283), r = pow(z.unit(), 0.8) * s, free = x.pos + V(cos(a), sin(a) * 0.86) * r
                let ring = k == 0 ? 0 : k < 7 ? 1 : k < 19 ? 2 : 3, first = [0, 1, 7, 19][ring], h = ring == 0 ? 0 : Double(k - first) / Double(ring * 6) * 6.283
                let tidy = x.pos + V(cos(h), sin(h)) * Double(ring) * s * 0.36, q = free + (tidy - free) * w.glass
                d.add(.glow, q, 3.6 + z.range(0, 2.4), lamp, (0.55 + 0.45 * Float(z.unit())) * bright)
            }
        }
        switch era {
        case .dawn: for (i, b) in bands.enumerated() { let f = 1 + 0.25 * sin(t * 11 + Double(i) * 2); d.add(.glow, b.pos, 17 * f, [1, 0.46, 0.16], 0.5); d.add(.glow, b.pos, 5, [1, 0.82, 0.5], 0.9) }
        case .war:
            for f in forces { let v = w.towns[f.to].pos - f.pos, c = World.flags[f.nation % 5]; d.add(.glow, f.pos, f.air ? 9 : 15, c, 0.8); d.add(.bond, f.pos - v.unit * 5, f.air ? 9 : 5, c, 0.9, a: f.air ? 0.9 : 2, turn: atan2(v.y, v.x)) }
        case .nuclear:
            for (n, x) in w.towns.enumerated() where !x.gone {
                let have = Int(arms[World.side(x.nation)] / 5200)
                for k in 0..<have { let a = Double(k) * 2.4 + Double(n), q = x.pos + V(cos(a), sin(a)) * (17 + Double(k) * 1.8), on = alarm > 0 ? 0.5 + 0.5 * sin(t * 12) : 0; d.add(.ball, q, 2.2 + 1.6 * on * alarm, [1, 0.22, 0.18], 1, a: -1); d.add(.glow, q, 9 + 14 * on * alarm, [1, 0.20, 0.16], 0.7) }
            }
        case .rebuild: web(&d, w, 0.30 * Float(ramp(p, 0.62, 0.86)))
        case .mind: web(&d, w, 0.30); school(&d)
        case .singular: web(&d, w, 0.30); sphere(&d, Self.heart, 40 + 70 * ramp(log10(mind), 0, 8), [0.48, 0.86, 1], w)
        case .weapon:
            web(&d, w, 0.30 * Float(1 - ramp(p, 0.1, 0.3)))
            for (i, h) in hearts().enumerated() { sphere(&d, h, 110 - 24 * ramp(p, 0.08, 0.3), i == 0 && p > 0.1 ? [1, 0.68, 0.36] : [0.48, 0.80, 1], w, side: p > 0.1 ? i : nil); ring(&d, h, ramp(p, 0.30, 0.42)) }
        case .fall where bloom:
            let h = hearts(), k = ramp(p, 0.24, 0.42), warm: SIMD3<Float> = [1, 0.68, 0.36], cool: SIMD3<Float> = [0.48, 0.80, 1], one: SIMD3<Float> = [0.94, 0.86, 0.72]
            web(&d, w, 0.30 * Float(ramp(p, 0.3, 0.5)))
            if h.count == 2 { for (i, q) in h.enumerated() { sphere(&d, q, 86 + 10 * k, (i == 0 ? warm : cool) * Float(1 - k) + one * Float(k * 0.7), w, side: i); ring(&d, q, 1 - k) } }
            else { sphere(&d, h[0], 96, one, w); ring(&d, h[0], ramp(p, 0.42, 0.50) * (1 - ramp(p, 0.8, 1))) }
            for s in ships { for k in 0..<12 { d.add(.glow, s.pos - s.way * Double(k) * (3 + 5 * min(2, s.age)), 9 - Double(k) * 0.6, k == 0 ? [1, 1, 1] : [1, 0.80, 0.52], Float(1 - Double(k) / 12) * 0.9) } }
        case .fall:
            let k = 1 - ramp(p, 0.20, 0.36)
            if k > 0.01 { for (i, h) in hearts().enumerated() { sphere(&d, h, 86 * (0.7 + 0.3 * k), (i == 0 ? [1, 0.68, 0.36] : [0.48, 0.80, 1]) * Float(k), w, side: i); ring(&d, h, k) } }
        default: break
        }
        for f in flights {
            for k in 0..<(dark ? 14 : 7) {
                let u = f.age / f.time - Double(k) * 0.022; guard u > 0 else { break }
                let q = f.from + (f.to - f.from) * u + V(0, sin(.pi * u) * f.rise)
                d.add(.glow, q, (dark ? 11 : 5.5) - Double(k) * 0.35, f.tint, Float(1 - Double(k) / 14) * (dark ? 0.9 : k == 0 ? 0.95 : 0.35))
            }
        }
        drawSparks(&d); drawDrops(&d)
    }
    /// 町と町をつなぐ、見えない線
    private func web(_ d: inout Drawing, _ w: World, _ k: Float) {
        guard k > 0.01 else { return }
        for (n, r) in w.roads.enumerated() where !w.towns[r.a].gone && !w.towns[r.b].gone {
            let a = w.towns[r.a].pos, v = w.towns[r.b].pos - a
            for j in 0..<2 { let u = (t * 0.55 + Double(n) * 0.31 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); d.add(.glow, a + v * u, 5, [0.45, 0.86, 1], k * 2.4) }
            d.add(.bond, a + v * 0.5, v.len * 0.5, [0.35, 0.75, 1], k * 0.55, a: 1, turn: atan2(v.y, v.x))
        }
    }
    /// 学んでいる網と、その網がいま思いえがいている地図
    private func school(_ d: inout Drawing) {
        guard let brain else { return }
        let show = Float(ramp(p, 0.06, 0.14) * (1 - ramp(p, 0.94, 1)))
        for (i, m) in map.enumerated() {
            let land = view[i] > 0.5, sure = abs(view[i] - 0.5) * 2
            d.add(.glow, m.at, 7.5, land == m.land ? (land ? [0.42, 1, 0.62] : [0.30, 0.55, 1]) : [1, 0.30, 0.26], (0.16 + 0.50 * sure) * show)
        }
        let o = V(-318, 190), H = Brain.hidden
        d.add(.crater, o + V(42, 0), 260, [0.01, 0.015, 0.03], 0.92 * show)
        func at(_ l: Int, _ i: Int) -> V { let n = [Brain.inputs, H, H, 1][l]; return o + V(Double(l) * 88 - 90, (Double(i) - Double(n - 1) / 2) * 15) }
        func line(_ a: V, _ b: V, _ w: Float) { let v = b - a, s = min(1, abs(w)); if s > 0.12 { d.add(.bond, a + v * 0.5, v.len * 0.5, w > 0 ? [0.45, 0.85, 1] : [1, 0.55, 0.35], s * 0.36 * show, a: 0.8, turn: atan2(v.y, v.x)) } }
        for j in 0..<H { for i in 0..<Brain.inputs { line(at(0, i), at(1, j), brain.a[j * (Brain.inputs + 1) + i] * 0.7) }; for i in 0..<H { line(at(1, i), at(2, j), brain.b[j * (H + 1) + i] * 0.7) }; line(at(2, j), at(3, 0), brain.c[j] * 0.7) }
        for l in 0..<4 { for i in 0..<[Brain.inputs, H, H, 1][l] { let q = at(l, i), f = 0.6 + 0.4 * sin(t * 5 + Double(i * 3 + l * 5)); d.add(.glow, q, 13, [0.45, 0.85, 1], Float(f) * 0.5 * show); d.add(.ball, q, 4.4, [0.75, 0.93, 1], show, a: -1) } }
    }
    private func sphere(_ d: inout Drawing, _ at: V, _ r: Double, _ c: SIMD3<Float>, _ w: World, side: Int? = nil) {
        let a = t * 0.5, b = 0.42, s = (sin(a), cos(a)), q = ball.map { v -> (V, Double) in
            let x = v.x * s.1 + v.z * s.0, z = -v.x * s.0 + v.z * s.1, y = v.y * cos(b) - z * sin(b), k = v.y * sin(b) + z * cos(b)
            return (at + V(x, y) * r, k)
        }
        // 町から、光の糸がのぼっていく
        for (n, x) in w.towns.enumerated() where !x.gone && (side == nil || World.side(x.nation) == side) {
            let v = at - x.pos, u = (t * 0.35 + Double(n) * 0.17).truncatingRemainder(dividingBy: 1)
            d.add(.bond, x.pos + v * 0.5, v.len * 0.5, c, 0.055, a: 0.9, turn: atan2(v.y, v.x)); d.add(.glow, x.pos + v * u, 6, c, 0.55)
        }
        d.add(.crater, at, r * 1.25, [0.01, 0.015, 0.03], 0.55); d.add(.glow, at, r * 2.3, c, 0.38)
        for (i, j) in net { let m = q[i].0, v = q[j].0 - m, k = (q[i].1 + q[j].1) * 0.5; d.add(.bond, m + v * 0.5, v.len * 0.5, c, Float(0.16 + 0.30 * (k + 1) / 2 + 0.12 * sin(t * 4 + Double(i))), a: 1, turn: atan2(v.y, v.x)) }
        for (i, v) in q.enumerated() { d.add(.glow, v.0, 6 + 5 * (v.1 + 1) / 2, c * 0.6 + [0.4, 0.4, 0.4], Float(0.35 + 0.6 * (v.1 + 1) / 2) * Float(0.7 + 0.3 * sin(t * 6 + Double(i) * 1.7))) }
        d.add(.star, at, r * 0.8, c, 0.55)
    }
    /// 反物質をためる輪
    private func ring(_ d: inout Drawing, _ at: V, _ k: Double) {
        guard k > 0.01 else { return }
        d.add(.orbit, at, 150, [0.80, 0.62, 1], Float(k) * 0.8, a: 0.34); d.add(.orbit, at, 158, [0.80, 0.62, 1], Float(k) * 0.4, a: 0.34)
        for i in 0..<20 { let a = Double(i) / 20 * 6.283 - t * 2.2; d.add(.glow, at + V(cos(a), sin(a) * 0.34) * 154, 8, [0.86, 0.66, 1], Float(k) * 0.9) }
    }

    // MARK: さわる

    override func touch(_ at: V) {
        guard !over else { return }
        switch era {
        case .dawn, .rise:
            let used = Set(w.towns.map(\.spot))
            guard let s = w.spots.indices.filter({ !used.contains($0) }).min(by: { (w.spots[$0].pos - at).len < (w.spots[$1].pos - at).len }) else { return }
            let near = w.alive.min { (w.towns[$0].pos - at).len < (w.towns[$1].pos - at).len }, k = w.open(s, nation: near.map { w.towns[$0].nation } ?? 0, dice: &dice)
            if let near { w.join(near, k) }; settle(k)
        case .war: cosmos.deed(0.05); truce = 4; forces = []; wave(at, 300, [0.62, 0.90, 1], 2.2)
        case .nuclear: cosmos.deed(0.05); arms = arms.map { $0 * 0.6 }; alarm = 0; wave(at, 240, [0.62, 0.90, 1], 2)
        case .rebuild: cosmos.deed(0.02); for _ in 0..<6 { fly() }
        case .mind: study = 4; flash(V(-276, 190), 160, [0.5, 0.88, 1])
        case .singular: cosmos.deed(0.04); wave(at, 120, [0.5, 0.88, 1], 1.4); let v = Self.heart - at; for _ in 0..<5 { photon(at + dice.way() * 12, v.unit, [0.6, 0.9, 1], speed: 260, life: v.len / 260, size: 24) }
        case .weapon: cosmos.deed(0.05); wave(at, 150, [0.94, 0.90, 0.78], 1.6); talk(true); talk(false)
        case .fall where bloom: launch(from: at)
        default: if p > 0.5, let k = w.towns.indices.min(by: { (w.towns[$0].pos - at).len < (w.towns[$1].pos - at).len }) { w.towns[k].gone = false; w.towns[k].people = 0.0002; w.towns[k].hurt = 0.2; w.towns[k].age = 0; flash(w.towns[k].pos, 90, [1, 0.8, 0.5]) }
        }
    }
}
