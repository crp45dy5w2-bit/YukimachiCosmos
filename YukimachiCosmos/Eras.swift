import Foundation

typealias V = SIMD2<Double>
extension SIMD2 where Scalar == Double {
    var len: Double { (x * x + y * y).squareRoot() }
    var unit: V { let l = len; return l > 1e-9 ? self / l : V(1, 0) }
    var side: V { V(-y, x) }
}
func ease(_ x: Double) -> Double { let k = min(1, max(0, x)); return k * k * (3 - 2 * k) }
func ramp(_ x: Double, _ a: Double, _ b: Double) -> Double { ease((x - a) / (b - a)) }

/// 種を決めれば、いつも同じ目が出るさいころ
struct Dice: Codable, RandomNumberGenerator {
    var state: UInt64
    mutating func unit() -> Double {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return Double((z ^ (z >> 31)) >> 11) / 9007199254740992
    }
    mutating func next() -> UInt64 { UInt64(unit() * 4294967296) << 32 | UInt64(unit() * 4294967296) }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    mutating func way() -> V { let a = range(0, 2 * .pi); return V(cos(a), sin(a)) }
    mutating func chance(_ p: Double) -> Bool { unit() < p }
}

/// 宇宙の 23 の章
enum Era: Int, CaseIterable, Codable {
    case bang, quarks, atoms, stars, molecules, sun, planet, ocean
    case life, evolution, dawn, rise, war, nuclear, rebuild, mind, singular, weapon, fall
    case solar, giant, fading, death
    /// 名前、題のそえがき、さわると起きること、背景の絵の番号、等倍で見たときの長さ（秒）
    private static let table: [(name: String, note: String, act: String, scene: Int, length: Double)] = [
        ("ビッグバン", "一点から、エネルギーがあふれ出す", "火花をちらす", 0, 16),
        ("素粒子の誕生", "光から粒が生まれ、クォークが集まって陽子になる", "粒の対をつくる", 11, 44),
        ("原子の誕生", "冷えた光の中で、粒がくっつきはじめる", "粒をまく", 1, 38),
        ("最初の星", "ガスが重力で集まり、火がともる", "星を爆発させる", 2, 52),
        ("分子の誕生", "星の灰が、冷たい雲の中で手をつなぐ", "原子をまく", 3, 36),
        ("太陽の誕生", "雲がつぶれてまわりだし、中心に火がともる", "ガスをくわえる", 10, 40),
        ("地球の誕生", "円盤のかたすみで、ちりと岩がぶつかって育つ", "岩を投げる", 4, 38),
        ("海と陸", "雨がふり、海がみち、陸がうかぶ", "いん石を落とす", 5, 32),
        ("生命の誕生", "海の底で、自分の写しをつくるものがあらわれる", "部品をまく", 13, 42),
        ("進化", "食べて、ふえて、少しずつ変わっていく", "いん石を落とす", 14, 54),
        ("文明の誕生", "川のそばに種をまき、町をつくる", "町をひらく", 12, 34),
        ("文明の進化", "道がのび、船がわたり、町に灯りがともる", "町をひらく", 12, 38),
        ("戦争", "国ざかいで、灯りが消えていく", "停戦をよびかける", 12, 34),
        ("核兵器の誕生", "人が、原子の芯をわる力を手にする", "軍縮をよびかける", 12, 38),
        ("文明の再進化", "こわれた町に、もう一度灯りがともる", "飛行機をとばす", 12, 38),
        ("人工知能の誕生", "機械が、まちがいから学びはじめる", "もっと学ばせる", 12, 38),
        ("シンギュラリティ", "知能が、知能をつくりはじめる", "問いかける", 12, 36),
        ("超兵器の誕生", "二つの知能が、消えたはずのものをつくる", "話しあわせる", 12, 34),
        ("文明の崩壊", "灯りが、ひとつずつ消えていく", "灯りをともす", 12, 46),
        ("太陽系", "八つの星が、太陽のまわりをまわる", "彗星をよぶ", 6, 34),
        ("太陽の老い", "太陽がふくらみ、近くの星をのみこむ", "遠くの星を爆発させる", 7, 44),
        ("冷えていく宇宙", "星がひとつずつ、消えていく", "星をともす", 8, 46),
        ("熱的死", "もう、なにも起きない", "なにかをする", 9, 40)
    ]
    var name: String { Self.table[rawValue].name }
    var note: String { Self.table[rawValue].note }
    var act: String { Self.table[rawValue].act }
    var scene: Int { Self.table[rawValue].scene }
    var length: Double { Self.table[rawValue].length }
    /// 人の時代。地図の上で見る
    var human: Bool { rawValue >= Era.dawn.rawValue && rawValue <= Era.fall.rawValue }
    /// いのちのある星でだけ、見られる章
    var alive: Bool { self == .life || self == .evolution || human }

    /// 宇宙の年齢を、10 を底とした秒の対数で。見せたいことの起きる時刻に合わせて、進み方を変える
    func clock(_ p: Double) -> Double {
        // いのちの章は、「いま」から何年前（あと）かで決める
        let years: [(Double, Double)]? = switch self {
        case .life: [(0, -3.8e9), (0.4, -3.7e9), (1, -2.7e9)]
        case .evolution: [(0, -2.7e9), (0.24, -7.2e8), (0.36, -5.6e8), (0.50, -3.7e8), (0.70, -6.6e7), (0.89, -2e6), (1, -1.2e4)]
        case .dawn: [(0, -1.2e4), (0.4, -7000), (1, -3000)]
        case .rise: [(0, -3000), (0.35, -600), (0.7, -200), (1, -112)]
        case .war: [(0, -112), (1, -82)]
        case .nuclear: [(0, -82), (0.3, -80), (0.72, -42), (1, -35)]
        case .rebuild: [(0, -35), (1, -12)]
        case .mind: [(0, -12), (0.6, 0), (1, 6)]
        case .singular: [(0, 6), (0.9, 24), (1, 25)]
        case .weapon: [(0, 25), (1, 50)]
        case .fall: [(0, 50), (0.34, 50.02), (0.55, 60), (0.8, 900), (1, 12000)]
        default: nil
        }
        func between(_ k: [(Double, Double)]) -> Double {
            let i = max(1, k.firstIndex { $0.0 >= p } ?? k.count - 1), a = k[i - 1], b = k[i]
            return a.1 + (b.1 - a.1) * min(1, max(0, (p - a.0) / (b.0 - a.0)))
        }
        if let years { return Sky.at(between(years)) }
        let knots: [(Double, Double)] = switch self {
        case .bang: [(0, -43), (0.1, -36), (0.16, -33), (1, -32)]
        case .quarks: [(0, -32), (0.22, -12), (0.50, -5), (0.70, -3), (0.88, 0), (1, 1)]
        case .atoms: [(0, 1), (0.08, 1.6), (0.32, 3), (0.46, 12.6), (0.60, 13.08), (1, 13.5)]
        case .stars: [(0, 13.5), (0.06, 15.55), (1, 16.5)]
        case .molecules: [(0, 16.5), (1, 17.4605)]
        case .sun: [(0, 17.4605), (1, 17.4629)]
        case .planet: [(0, 17.4629), (1, 17.4657)]
        case .ocean: [(0, 17.4657), (1, Sky.at(-3.8e9))]
        case .solar: [(0, Sky.at(12001)), (0.3, Sky.at(3e7)), (1, 17.7662)]
        case .giant: [(0, 17.7662), (1, 17.8415)]
        case .fading: [(0, 17.8415), (0.5, 21.5), (0.97, 106.5), (1, 107.5)]
        default: [(0, 107.5), (1, 113.5)]
        }
        return between(knots)
    }
}

enum Sky {
    static let year = 7.49910   // 1 年の秒数の対数
    /// いまの宇宙の年齢（年）
    static let now = 13.8e9
    static func at(_ years: Double) -> Double { log10(now + years) + year }
    /// 「いま」から見た言い方。人のいるころは、宇宙の年齢ではどれも 138 億年になってしまう
    static func ago(_ t: Double) -> String {
        let y = pow(10, t - year) - now, n = abs(y)
        if n < 3 { return "いま" }
        let s = n >= 1e8 ? "\(Int((n / 1e8).rounded()))億年" : n >= 1e4 ? "\(Int((n / 1e4).rounded()))万年" : "\(n < 100 ? Int(n.rounded()) : Int((n / 10).rounded()) * 10)年"
        return s + (y < 0 ? "前" : "後")
    }
    /// 宇宙の温度（K の対数）。放射の時代、物質の時代、暗黒エネルギーの時代をつないだもの
    private static let curve: [(t: Double, k: Double)] = [
        (-43, 32), (-36, 28.2), (-6, 13), (0, 10.1), (2.3, 9), (12.2, 4), (13.08, 3.477), (13.5, 3.2), (15.8, 1.7),
        (16.5, 1.27), (17.46, 0.59), (17.639, 0.435), (17.84, 0.25), (18.3, -0.6), (18.5, -1.7), (18.9, -5), (19.3, -13.5), (19.55, -25), (19.7, -29.6), (113.5, -29.6)]
    static func heat(_ t: Double) -> Double {
        guard let i = curve.firstIndex(where: { $0.t >= t }), i > 0 else { return t < 0 ? 32 : -29.6 }
        let a = curve[i - 1], b = curve[i]
        return a.k + (b.k - a.k) * (t - a.t) / (b.t - a.t)
    }

    private static func sup(_ n: Int) -> String { String(String(n).map { ["-": "⁻", "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"][$0] ?? $0 }) }
    static func age(_ t: Double) -> (String, String) {
        if t < -2 { return ("10" + sup(Int(t.rounded())), "秒") }
        let s = pow(10, min(t, 300))
        if s < 60 { return (String(format: s < 1 ? "%.2f" : "%.0f", s), "秒") }
        if s < 3600 { return (String(format: "%.0f", s / 60), "分") }
        if s < 86400 { return (String(format: "%.0f", s / 3600), "時間") }
        let y = t - year, n = pow(10, min(y, 300))
        if y < 0 { return (String(format: "%.0f", s / 86400), "日") }
        if n < 1e4 { return (Int(n).formatted(), "年") }
        if n < 1e8 { return ("\(Int(n / 1e4).formatted())万", "年") }
        if n < 1e10 { return (String(format: "%.1f億", n / 1e8), "年") }
        if n < 1e12 { return (String(format: "%.0f億", n / 1e8), "年") }
        return ("10" + sup(Int(y.rounded())), "年")
    }
    static func ageText(_ t: Double) -> String { let a = age(t); return a.0 + a.1 }
    static func heatText(_ k: Double) -> String {
        if k >= 5 || k < -2 { return "10" + sup(Int(k.rounded())) + " K" }
        let v = pow(10, k)
        return (v >= 100 ? Int(v).formatted() : String(format: v >= 1 ? "%.1f" : "%.2f", v)) + " K"
    }
}

/// 素粒子と元素と分子
struct Matter: Identifiable {
    enum Sort { case particle, element, molecule }
    let id: String, name: String, about: String
    /// 図鑑の絵。元素の記号と場所
    let shape: [(El, Double, Double)]
    var sort = Sort.molecule
    /// どの章で生まれるか
    var home: Era { switch sort { case .particle: .quarks; case .element: shape[0].0.origin.home; case .molecule: id == "O2" ? .evolution : .molecules } }
    /// 見ていないときに書いておく、生まれたころの時刻
    var usual: Double { home.clock((sort == .particle && shape.count == 1) ? 0.1 : home == .quarks ? 0.55 : 0.7) }
    /// 1 から 9 までの数字を、下つきにした式
    var formula: String { sort == .particle ? String(id.dropFirst(2)) : String((["CHN": "HCN", "CH4O": "CH3OH", "CH2O2": "HCOOH", "CH3N": "CH2NH", "CH5N": "CH3NH2", "CHNO": "HNCO", "CH3NO": "HCONH2"][id] ?? id).map { ["2": "₂", "3": "₃", "4": "₄"][$0] ?? $0 }) }

    static let all = particles + elements + molecules
    private static let particles = Quantum.all.enumerated().map { Matter(id: Quantum.id($0), name: $1.name, about: $1.about, shape: [(.quantum($0), 0, 0)], sort: .particle) } + [
        Matter(id: "p:p", name: "陽子", about: "アップ二つと、ダウン一つの集まり。水素の原子の芯そのもの。", shape: [(.quantum(0), -0.62, 0.36), (.quantum(0), 0.62, 0.36), (.quantum(1), 0, -0.72)], sort: .particle),
        Matter(id: "p:n", name: "中性子", about: "アップ一つと、ダウン二つの集まり。ひとりでいると、15 分ほどで陽子に変わる。", shape: [(.quantum(1), -0.62, 0.36), (.quantum(1), 0.62, 0.36), (.quantum(0), 0, -0.72)], sort: .particle)]
    private static let elements = El.elements.map { Matter(id: $0.symbol, name: $0.info.name, about: $0.info.about, shape: [($0, 0, 0)], sort: .element) }
    private static let molecules: [Matter] = [
        .init(id: "H2", name: "水素分子", about: "冷えた宇宙で、水素の原子が二つ手をつないだもの。最初の星の材料になった。", shape: [(.H, -0.5, 0), (.H, 0.5, 0)]),
        .init(id: "H2O", name: "水", about: "ちりの表面で氷としてでき、のちに海になる。", shape: [(.O, 0, 0.1), (.H, -0.85, -0.5), (.H, 0.85, -0.5)]),
        .init(id: "CO2", name: "二酸化炭素", about: "生まれたばかりの星の空気を、あたためる。", shape: [(.O, -1.15, 0), (.C, 0, 0), (.O, 1.15, 0)]),
        .init(id: "CH4", name: "メタン", about: "炭素が、四つの水素と手をつないだもの。", shape: [(.C, 0, 0), (.H, 0.75, 0.75), (.H, -0.75, 0.75), (.H, 0.75, -0.75), (.H, -0.75, -0.75)]),
        .init(id: "NH3", name: "アンモニア", about: "つんとしたにおいの分子。星のあいだの雲にも見つかっている。", shape: [(.N, 0, 0.15), (.H, 0, -0.95), (.H, -0.95, 0.55), (.H, 0.95, 0.55)]),
        .init(id: "N2", name: "窒素分子", about: "いまの地球の空気の、およそ 8 割をしめる。", shape: [(.N, -0.55, 0), (.N, 0.55, 0)]),
        .init(id: "O2", name: "酸素分子", about: "宇宙ではとても少ない。地球では、生き物が光合成でつくり出した。", shape: [(.O, -0.55, 0), (.O, 0.55, 0)]),
        .init(id: "SiO2", name: "二酸化ケイ素", about: "石英や砂の成分。陸のもとになる。", shape: [(.O, -1.25, 0), (.Si, 0, 0), (.O, 1.25, 0)]),
        .init(id: "CH2O", name: "ホルムアルデヒド", about: "星のあいだの雲で見つかっている。生命の材料に、少し近づいた分子。", shape: [(.C, 0, 0), (.O, 0, 1.15), (.H, -0.9, -0.6), (.H, 0.9, -0.6)]),
        .init(id: "CH4O", name: "メタノール", about: "いちばん小さなアルコール。冷たい雲の氷の中でできる。", shape: [(.C, -0.55, 0), (.O, 0.6, 0), (.H, 1.35, -0.6), (.H, -1.45, 0.1), (.H, -0.7, 0.95), (.H, -0.7, -0.95)]),
        .init(id: "H2O2", name: "過酸化水素", about: "消毒液の成分。星のあいだの雲でも見つかっている。", shape: [(.O, -0.55, 0), (.O, 0.55, 0), (.H, -1.2, 0.8), (.H, 1.2, -0.8)]),
        .init(id: "H2S", name: "硫化水素", about: "くさった卵のにおい。火山のガスにふくまれる。", shape: [(.S, 0, 0.1), (.H, -0.9, -0.6), (.H, 0.9, -0.6)]),
        .init(id: "HCl", name: "塩化水素", about: "水にとけると塩酸になる。", shape: [(.Cl, 0.4, 0), (.H, -0.75, 0)]),
        .init(id: "NaCl", name: "塩化ナトリウム", about: "塩。年老いた星のまわりでは、一組だけの気体で見つかっている。", shape: [(.Na, -0.65, 0), (.Cl, 0.65, 0)]),
        .init(id: "MgO", name: "酸化マグネシウム", about: "岩石の材料のひとつ。", shape: [(.Mg, -0.6, 0), (.O, 0.6, 0)]),
        .init(id: "PH3", name: "ホスフィン", about: "リンと水素の分子。木星や土星の空気にもある。", shape: [(.P, 0, 0.15), (.H, 0, -1.0), (.H, -1.0, 0.6), (.H, 1.0, 0.6)]),
        .init(id: "SiH4", name: "シラン", about: "ケイ素が、四つの水素と手をつないだもの。", shape: [(.Si, 0, 0), (.H, 0.8, 0.8), (.H, -0.8, 0.8), (.H, 0.8, -0.8), (.H, -0.8, -0.8)]),
        .init(id: "CH2O2", name: "ギ酸", about: "アリが出す、すっぱい酸。星のあいだの雲にもある。", shape: [(.C, 0, 0), (.O, 0, 1.15), (.O, 1.0, -0.6), (.H, -0.9, -0.6), (.H, 1.8, -0.1)]),
        .init(id: "CH3N", name: "メタンイミン", about: "アミノ酸に近づく、とちゅうの分子。", shape: [(.C, -0.55, 0), (.N, 0.55, 0), (.H, -1.2, 0.8), (.H, -1.2, -0.8), (.H, 1.25, 0.7)]),
        .init(id: "CH5N", name: "メチルアミン", about: "魚のようなにおい。アミノ酸の材料になる。", shape: [(.C, -0.55, 0), (.N, 0.6, 0), (.H, -1.45, 0.1), (.H, -0.7, 0.95), (.H, -0.7, -0.95), (.H, 1.3, 0.7), (.H, 1.3, -0.7)]),
        .init(id: "CHNO", name: "イソシアン酸", about: "炭素・水素・窒素・酸素。生命のおもな四つの元素がそろう、いちばん小さな分子のひとつ。", shape: [(.N, -1.0, 0), (.C, 0, 0), (.O, 1.1, 0), (.H, -1.7, 0.7)]),
        .init(id: "CH3NO", name: "ホルムアミド", about: "たんぱく質の「つなぎ目」と、同じつながりをもつ。", shape: [(.C, 0, 0), (.O, 0.2, 1.15), (.N, 1.0, -0.6), (.H, -0.95, -0.4), (.H, 1.9, -0.1), (.H, 1.0, -1.5)]),
        .init(id: "CHN", name: "シアン化水素", about: "毒だけれど、アミノ酸の材料にもなる。", shape: [(.H, -1.15, 0), (.C, -0.1, 0), (.N, 1.0, 0)]),
    ]
    static let table = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
