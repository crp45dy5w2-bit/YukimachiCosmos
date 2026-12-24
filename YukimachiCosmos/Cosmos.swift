import Foundation

struct News: Codable, Identifiable {
    enum Sort: Int, Codable { case era, born, event, end }
    let id: Int, sort: Sort, text: String, era: Era, clock: Double
}
/// 実験で変えられる条件
struct Laws: Codable { var gravity = 1.0, expansion = 1.0, water = 1.0, sun = 1.0 }

/// ひとつの宇宙。いまの章と、章をまたいで残るもの。画面のことは何も知らない
final class Cosmos {
    static let width = 1200.0, height = 760.0, middle = V(600, 380)
    var laws = Laws() 
    private(set) var stage: Stage
    /// 前の章。重なりながら消えていく
    private(set) var leaving: Stage?, blend = 1.0
    private(set) var news: [News] = []
    private(set) var found: [String: Double] = [:]
    /// 重い元素のめぐみ。最初の星が、どれだけ爆発したか。1 がふつう
    var metals = 1.0
    var hydrogen = 0.0, helium = 0.0
    /// いのちの生まれる星になったか。ならなければ、いのちと文明の章はとばされる
    var town = true
    /// 文明の舞台。章をまたいで受けつぐ
    var world: World?, land: UInt64 = 0
    /// 第19章の分かれ道。進化なら true、崩壊なら false、まだ決まっていなければ nil
    private(set) var fate: Bool?
    /// この先のえらび方
    enum Wish: Int, CaseIterable { case drift, fall, bloom; var name: String { ["なりゆき", "崩壊", "進化"][rawValue] } }
    var wish = Wish.drift
    /// 章ごとの、信頼をふやした行い（停戦、軍縮、話しあい）
    private(set) var deeds: [Int: Double] = [:]
    /// 何度目の宇宙か。「ひかりあれ」で、ひとつ増える
    private(set) var turn = 1
    /// 船の光が一点にちぢみきった。つぎの宇宙をはじめるとき
    var reborn = false
    /// 熱的死のあと、超知能が言うのを待っているか
    var canSpeak: Bool { ended && spread && (stage as? DeathStage)?.word == nil }
    func speak() { if canSpeak { (stage as? DeathStage)?.speak() } }
    /// 人が、ほかの星へ広がった宇宙か
    var spread: Bool { town && fate == true && era.rawValue > Era.fall.rawValue }
    /// 「海と陸」でできた地球の、海と氷。あとの章でも、その姿で出す
    var sea = 0.69, ice = 0.14
    private(set) var ended = false
    private(set) var dice: Dice
    private var nextID = 1, quiet = false

    init(seed: UInt64, turn: Int = 1) {
        dice = Dice(state: seed); stage = Stage(); self.turn = turn; enter(.bang)
        if turn > 1 { tell(.event, "「ひかりあれ」。\(turn) 度目の宇宙がはじまった") }
    }

    var era: Era { stage.era }
    var clock: Double { era.clock(stage.p) }
    var heat: Double { Sky.heat(clock) }

    func step(_ dt: Double) {
        if let l = leaving {
            blend += dt / 1.6
            if blend >= 1 { leaving = nil; blend = 1 } else { l.t += dt; l.step(dt) }
        }
        stage.t += dt
        stage.step(dt)
        guard stage.p >= 1, !ended else { return }
        stage.finish()
        let next = Era.allCases.first { $0.rawValue > era.rawValue && (town || !$0.alive) }
        if let next { leaving = stage; blend = 0; enter(next) }
        else { ended = true; tell(.end, "熱的死。宇宙から、あたたかさのちがいがなくなった") }
    }
    private func enter(_ e: Era) {
        let s: Stage = switch e {
        case .bang: BangStage()
        case .quarks: QuarkStage()
        case .atoms: AtomStage()
        case .stars: StarStage()
        case .molecules: MoleculeStage()
        case .sun: SunStage()
        case .planet: PlanetStage()
        case .ocean: OceanStage()
        case .life: LifeStage()
        case .evolution: EvolutionStage()
        case .dawn, .rise, .war, .nuclear, .rebuild, .mind, .singular, .weapon, .fall: CivStage()
        case .solar: SolarStage()
        case .giant: GiantStage()
        case .fading: FadingStage()
        case .death: DeathStage()
        }
        s.era = e; s.cosmos = self; s.dice = Dice(state: dice.state &+ UInt64(e.rawValue) &* 7919)
        if e.human { settle(e) }
        if e.rawValue >= Era.fall.rawValue, town, fate == nil { fate = wish == .drift ? trust(at: Double(Era.fall.rawValue)) >= 0.5 : wish == .bloom }
        stage = s
        s.begin()
        if !quiet { tell(.era, "第\(e.rawValue + 1)章　\(name(e))") }
    }
    /// 信頼。0.5 をこえていれば、第19章は進化へ進む。宇宙ごとの生まれつきに、歴史のできごとと、見ている人の行いを足す
    var trust: Double { trust(at: min(Double(Era.fall.rawValue), Double(era.rawValue) + min(1, stage.p))) }
    private func trust(at x: Double) -> Double {
        var d = Dice(state: land &+ 1224)
        // 戦争、停戦、消えた町、押されなかったボタン、軍縮、つながり、わからない知能、二つの陣営、反物質
        let past: [(Era, Double, Double, Double)] = [(.war, 0.05, 0.60, -0.13), (.war, 0.90, 0.94, 0.06), (.nuclear, 0.32, 0.40, -0.09), (.nuclear, 0.70, 0.77, 0.10), (.nuclear, 0.80, 0.86, 0.06), (.rebuild, 0.40, 1, 0.07), (.singular, 0.5, 0.9, -0.05), (.weapon, 0.08, 0.30, -0.11), (.weapon, 0.34, 0.95, -0.06)]
        let born = d.range(0.44, 0.86), told = past.reduce(0) { $0 + $1.3 * ramp(x, Double($1.0.rawValue) + $1.1, Double($1.0.rawValue) + $1.2) }
        return min(1, max(0, born + told + deeds.reduce(0) { $0 + (Double($1.key) <= x ? $1.value : 0) }))
    }
    /// 信頼をふやす行い。ひとつの章でふやせるのは、0.2 まで
    func deed(_ k: Double) { deeds[era.rawValue] = min(0.2, (deeds[era.rawValue] ?? 0) + k) }

    func name(_ e: Era) -> String { if e != .fall { return e.name }; return switch path { case nil: "分かれ道"; case true?: "さらなる進化"; case false?: e.name } }
    func note(_ e: Era) -> String { if e == .bang, turn > 1 { return "船の光が、あたらしい宇宙になる" }; if e != .fall { return e.note }; return switch path { case nil: "崩壊か、進化か。信頼しだいで決まる"; case true?: "二つの知能が、話しはじめる"; case false?: e.note } }
    var act: String { era == .death && spread ? "光をわたす" : era == .fall && fate == true ? "船を送りだす" : era.act }
    private var path: Bool? { fate ?? (wish == .drift ? nil : wish == .bloom) }

    /// 文明の舞台を用意する。とちゅうの章から見るときは、それまでの歴史を早送りでつくる
    private func settle(_ e: Era) {
        if e == .dawn { land = dice.state &+ 77; world = nil; deeds = [:] }
        if let w = world, w.done == e.rawValue - 1 { return }
        if land == 0 { land = dice.state &+ 77 }
        world = World(seed: land, sea: sea)
        let was = quiet; quiet = true
        for k in Era.dawn.rawValue..<e.rawValue {
            let s = CivStage()
            s.era = Era(rawValue: k)!; s.cosmos = self; s.dice = Dice(state: land &+ UInt64(k) &* 7919); s.begin()
            while s.p < 1 { s.t += 1 / 15; s.step(1 / 15) }
            s.finish()
        }
        quiet = was
    }
    /// 章をえらんで、そこから見る
    func jump(_ e: Era, at p: Double = 0) {
        ended = false; leaving = nil; blend = 1; world = nil
        if p == 0 {
            // 前の章でした行いはのこる。分かれ道は、もどれば選びなおせる
            deeds = deeds.filter { $0.key < e.rawValue }
            if e.rawValue <= Era.fall.rawValue { fate = nil }
            // もどれば、その先で生まれたものも、まだないことになる。とばした章のものは、もう生まれている
            news.removeAll { $0.era.rawValue >= e.rawValue }; _ = dice.unit()
            found = found.filter { $0.value < e.clock(0) }
            // いのちのない星でも、その章をえらべば、いのちのある星として見せる
            if e.alive { town = true; if sea < 0.1 || sea > 0.9 || ice > 0.7 { sea = 0.69; ice = 0.14 } }
            catchUp(e)
        }
        if e.rawValue > Era.atoms.rawValue, hydrogen == 0 { hydrogen = 0.75; helium = 0.25 }
        if e.rawValue <= Era.atoms.rawValue { hydrogen = 0; helium = 0 }
        quiet = p > 0
        enter(e)
        if p > 0 { while stage.p < min(p, 0.999) { stage.t += 1 / 30; stage.step(1 / 30) } }
        quiet = false
    }
    func tell(_ s: News.Sort, _ t: String) {
        guard !quiet else { return }
        news.append(News(id: nextID, sort: s, text: t, era: era, clock: clock)); nextID += 1
    }
    /// 見ていない章で生まれたはずの、素粒子と元素を書きたす。分子は出会いしだいなので、足さない
    private func catchUp(_ e: Era) {
        for m in Matter.all where m.sort != .molecule && found[m.id] == nil && m.home.rawValue < e.rawValue && (!m.home.alive || town) { found[m.id] = m.usual }
    }
    /// 確認用。ぜんぶ見つかったことにする
    func findAll() { for m in Matter.all where found[m.id] == nil { found[m.id] = m.usual } }
    /// 生まれた元素の数
    var elements: Int { El.elements.reduce(0) { $0 + (found[$1.symbol] == nil ? 0 : 1) } }
    func find(_ id: String, quiet: Bool = false) {
        guard found[id] == nil, let m = Matter.table[id] else { return }
        found[id] = clock
        if quiet { return }
        tell(.born, "\(m.name)（\(m.formula)）が生まれた")
    }

    /// 宇宙の物質の、重さの割合
    var mix: [(El, Double)] {
        let made: Double = switch era { case .bang, .quarks, .atoms: 0; case .stars: Double((stage as? StarStage)?.blasts ?? 0) * 0.0005; default: 0.0098 * metals * (era.rawValue >= Era.planet.rawValue ? 1.6 : 1) }
        let h = hydrogen, he = helium, late = era == .fading ? 0.15 * ramp(stage.p, 0, 0.5) : era == .death ? 0.15 : 0
        return [(.H, h * (1 - made) - late), (.He, he * (1 - made) + late * 0.8), (.O, made * 0.52 + late * 0.1), (.C, made * 0.23 + late * 0.07), (.Fe, made * 0.08 + late * 0.03)]
    }
    /// 乱雑さ。もどることはない
    var entropy: Double { switch era { case .fading: 0.34 + 0.6 * stage.p; case .death: 0.94 + 0.06 * min(1, stage.p); default: 0.02 + 0.32 / 21 * (Double(era.rawValue) + stage.p) } }
    /// いま輝いている星。町の窓の数になる
    var lit: Int { stage.lit }

    // MARK: 続きから
    struct Saved: Codable { var version: Int? = 4; var town: Bool?, land: UInt64?, fate: Bool?, wish: Int?, deeds: [Int: Double]?, turn: Int?; let era: Era, p: Double, laws: Laws, metals, hydrogen, helium, sea, ice: Double, news: [News], found: [String: Double], dice: Dice }
    var saved: Saved { Saved(town: town, land: land, fate: fate, wish: wish.rawValue, deeds: deeds, turn: turn, era: era, p: min(1, stage.p), laws: laws, metals: metals, hydrogen: hydrogen, helium: helium, sea: sea, ice: ice, news: news, found: found, dice: dice) }
    convenience init(_ s: Saved) {
        self.init(seed: s.dice.state)
        turn = s.turn ?? 1
        laws = s.laws; metals = s.metals; hydrogen = s.hydrogen; helium = s.helium; found = s.found
        // 前の版の記録は、章が少なかったころのもの。番号をずらす。版なしは「太陽の誕生」が、2 は「素粒子の誕生」が、3 はいのちと文明がなかった
        func now(_ e: Era) -> Era {
            var n = e.rawValue
            if s.version == nil, n >= 4 { n += 1 }
            if (s.version ?? 1) < 3, n >= 1 { n += 1 }
            if (s.version ?? 1) < 4, n >= 8 { n += 11 }   // 生命の誕生から、文明の崩壊まで
            return Era(rawValue: n) ?? e
        }
        land = s.land ?? 0
        town = s.town ?? (s.sea > 0.1 && s.sea < 0.94 && s.ice < 0.8)
        wish = Wish(rawValue: s.wish ?? 0) ?? .drift; deeds = s.deeds ?? [:]
        // 分かれ道ができる前の記録は、みんな崩壊のほうを通った
        fate = s.fate ?? (now(s.era).rawValue >= Era.fall.rawValue ? false : nil)
        jump(now(s.era), at: max(0.001, s.p))
        deeds = s.deeds ?? [:]
        metals = s.metals; hydrogen = s.hydrogen; helium = s.helium
        sea = s.sea; ice = s.ice; town = s.town ?? town
        if (s.version ?? 1) < 4 { catchUp(era) }
        news = s.news.map { News(id: $0.id, sort: $0.sort, text: $0.text, era: now($0.era), clock: $0.clock) }; nextID = (s.news.map(\.id).max() ?? 0) + 1
    }
}

struct Reading { let label: String, value: Double, text: String }

/// 章のひとつ。中心は (0, 0)
class Stage {
    var era = Era.bang, t = 0.0, dice = Dice(state: 1)
    unowned var cosmos: Cosmos!
    var p: Double { t / era.length }
    var lit: Int { 0 }
    /// 背景の絵にわたす数
    var back: SIMD4<Float> { .zero }
    var more: SIMD4<Float> { .zero }
    var title: String { "" }
    var readings: [Reading] { [] }
    /// 目盛り。100 単位の長さと、その単位
    var ruler: (Double, String)? { nil }
    func begin() {}
    func step(_ dt: Double) {}
    func finish() {}
    func draw(_ d: inout Drawing) {}
    func touch(_ at: V) {}

    // MARK: 元素が生まれるところ

    /// 飛び出してくる、生まれたての原子
    struct Drop { var pos: V, vel: V, el: El, age = 0.0 }
    var drops: [Drop] = [], brew: [(el: El, at: V)] = [], pour = 0.0
    /// 周期表を出すか
    var table: Bool { false }
    /// その生まれ方でできる元素を、ひとつずつ出していく。はじめて生まれる数を返す
    @discardableResult func cook(_ set: [El], at: V) -> Int {
        let waiting = Set(brew.map(\.el)), fresh = set.filter { cosmos.found[$0.symbol] == nil && !waiting.contains($0) }
        let again = fresh.isEmpty ? (0..<9).map { _ in set[Int(dice.unit() * Double(set.count)) % set.count] } : []
        brew += (fresh + again).map { ($0, at) }
        return fresh.count
    }
    func pourDrops(_ dt: Double, every: Double = 0.09, speed: ClosedRange<Double> = 70...190, from: V? = nil) {
        pour -= dt
        while pour <= 0, !brew.isEmpty {
            pour += every
            let b = brew.removeFirst(), at = from ?? b.at
            drops.append(Drop(pos: at, vel: dice.way() * dice.range(speed.lowerBound, speed.upperBound), el: b.el))
            flash(at, 60, b.el.tint, 0.5)
            cosmos.find(b.el.symbol, quiet: true)
        }
        if brew.isEmpty { pour = 0 }
        for i in drops.indices { drops[i].age += dt; drops[i].pos += drops[i].vel * dt; drops[i].vel *= 1 - 0.5 * dt }
        drops.removeAll { $0.age > 4.5 }
    }
    /// 章がかわる前に、まだ出ていないものを出しきる
    func pourAll() { for b in brew { cosmos.find(b.el.symbol, quiet: true) }; brew = [] }
    func drawDrops(_ d: inout Drawing) {
        for x in drops {
            let k = Float(min(1, x.age * 6) * (1 - ramp(x.age, 3.2, 4.5))), r = 15 * min(1, 0.4 + x.age * 3)
            d.add(.glow, x.pos, r * 2.6, x.el.tint, 0.4 * k); d.add(.ball, x.pos, r, x.el.tint, k, a: Float(x.el.rawValue))
        }
    }

    // 光って消えるもの
    struct Spark { var pos: V, vel: V, size: Double, grow: Double, tint: SIMD3<Float>, kind: Kind, age = 0.0, life: Double, extra = 0.0, turn = 0.0 }
    var sparks: [Spark] = []
    func age(_ dt: Double) {
        for i in sparks.indices { sparks[i].age += dt; sparks[i].pos += sparks[i].vel * dt }
        sparks.removeAll { $0.age >= $0.life }
    }
    func drawSparks(_ d: inout Drawing) {
        for s in sparks {
            let k = s.age / s.life
            d.add(s.kind, s.pos, s.size + s.grow * (1 - pow(1 - k, 2)), s.tint, Float((1 - k) * min(1, s.age * 20 + 0.2)), a: Float(s.extra), turn: s.turn)
        }
    }
    func flash(_ at: V, _ size: Double, _ tint: SIMD3<Float>, _ life: Double = 0.8) {
        // 大きな光は、広くうすいにじみと、するどい芯に分ける
        let big = size > 140
        sparks.append(Spark(pos: at, vel: .zero, size: size * 0.5, grow: size * 0.5, tint: big ? tint * SIMD3(0.42, 0.34, 0.30) : tint, kind: .glow, life: life))
        if big { sparks.append(Spark(pos: at, vel: .zero, size: size * 0.55, grow: size * 0.1, tint: tint * 1.6, kind: .star, life: life * 0.8)) }
    }
    func wave(_ at: V, _ size: Double, _ tint: SIMD3<Float>, _ life: Double) { sparks.append(Spark(pos: at, vel: .zero, size: 4, grow: size, tint: tint, kind: .ring, life: life)) }
    func photon(_ at: V, _ way: V, _ tint: SIMD3<Float>, speed: Double = 330, life: Double = 1.6, size: Double = 26) { sparks.append(Spark(pos: at, vel: way * speed, size: size, grow: 0, tint: tint, kind: .photon, life: life, extra: 1, turn: atan2(way.y, way.x))) }
}

enum Kind: Float { case glow = 0, shell, ball, rock, star, ring, planet, photon, hole, orbit, sun, bond, world, smudge, crater }

/// 1 こまぶんの、描くものの一覧
struct Drawing {
    struct Inst { var place, color, a, b, c: SIMD4<Float> }
    var list: [Inst] = [], weight: Float = 1
    mutating func add(_ k: Kind, _ p: V, _ r: Double, _ c: SIMD3<Float>, _ alpha: Float = 1, a: Float = 0, a2: Float = 0, a3: Float = 0, turn: Double = 0, b: SIMD4<Float> = .zero, c e: SIMD4<Float> = .zero) {
        guard alpha > 0.002, r > 0 else { return }
        list.append(Inst(place: [Float(p.x + Cosmos.middle.x), Float(p.y + Cosmos.middle.y), Float(r), Float(turn)], color: SIMD4(c, alpha * weight), a: [k.rawValue, a, a2, a3], b: b, c: e))
    }
}
