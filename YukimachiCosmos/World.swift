import Foundation

/// 文明の舞台。地形、町、道、国。9 つの章で受けつぐ
final class World {
    static let nx = 248, ny = 160, cell = 5.0, size = V(1240, 800)
    /// 高さ（0.5 が海面）、しめりけ、川。画面の下の段から順に
    private(set) var high: [Float], wet: [Float], river: [Float]
    /// 画面に出すための絵。Lens が一度だけつくる
    var picture: AnyObject?
    /// どの章まで終わったか
    var done = -1

    struct Spot { let pos: V, rich: Double }
    /// 町は、くらしやすい場所から順にできる
    private(set) var spots: [Spot] = []
    struct Town { let spot: Int, pos: V, rich: Double, seed: UInt64; var nation: Int, people = 0.002, age = 0.0, hurt = 0.0, gone = false }
    struct Road { let a: Int, b: Int, sea: Bool; var age = 0.0 }
    struct Scar { let pos: V, r: Double; var age = 0.0 }
    var towns: [Town] = [], roads: [Road] = [], scars: [Scar] = []
    /// 電気の灯り、知能の街なみ、冬、ちり、森
    var electric = 0.0, glass = 0.0, winter = 0.0, dust = 0.0, wild = 1.0
    var lost = 0.0

    static let flags: [SIMD3<Float>] = [[1, 0.62, 0.36], [0.45, 0.74, 1], [0.66, 0.92, 0.50], [0.95, 0.58, 0.86], [0.98, 0.86, 0.42]]

    init(seed: UInt64, sea: Double) {
        let nx = Self.nx, ny = Self.ny
        var dice = Dice(state: seed)
        let table = (0..<256).map { _ in Float(dice.unit()) }, shift = (0..<256).map { _ in Int(dice.unit() * 256) }
        func at(_ i: Int, _ j: Int) -> Float { table[(shift[i & 255] + j) & 255] }
        func noise(_ x: Float, _ y: Float) -> Float {
            let i = Int(floor(x)), j = Int(floor(y)); var u = x - floor(x), v = y - floor(y)
            u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
            let a = at(i, j) + (at(i + 1, j) - at(i, j)) * u, b = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * u
            return a + (b - a) * v
        }
        func fbm(_ x: Float, _ y: Float, _ n: Int) -> Float { var s: Float = 0, a: Float = 0.5, x = x, y = y; for _ in 0..<n { s += a * noise(x, y); (x, y) = (x * 1.6 - y * 1.2 + 17.1, x * 1.2 + y * 1.6 + 9.7); a *= 0.5 }; return s }
        var h = [Float](repeating: 0, count: nx * ny), w = h, r = h
        for j in 0..<ny { for i in 0..<nx {
            let x = Float(i) / 52, y = Float(j) / 52, a = fbm(x * 1.3 + 40, y * 1.3, 3), b = fbm(x * 1.3, y * 1.3 + 70, 3)
            h[j * nx + i] = fbm(x + a * 1.5, y + b * 1.5, 6); w[j * nx + i] = fbm(x * 1.7 + 90, y * 1.7 + 30, 4)
        } }
        // 陸の広さは、「海と陸」の章でできた海の量で決まる
        let part = min(0.66, max(0.24, 1.02 - 0.86 * sea)), rank = h.sorted(), level = rank[Int(Double(rank.count - 1) * (1 - part))], top = rank.last! - level, deep = level - rank[0]
        for k in h.indices { let v = h[k] - level; h[k] = 0.5 + 0.5 * (v > 0 ? v / top : v / deep) }
        // 川は、高いところから低いほうへ。くぼみにはまったら、いちばん低いふちをこえる
        let hills = h.indices.filter { h[$0] > 0.70 }
        for _ in 0..<44 where !hills.isEmpty {
            var k = hills[Int(dice.unit() * Double(hills.count))], seen = Set<Int>(), path: [Int] = [], reached = false
            for _ in 0..<260 {
                seen.insert(k); path.append(k)
                let i = k % nx, j = k / nx
                if h[k] < 0.5 { reached = true; break }
                var best = -1
                for dj in -1...1 { for di in -1...1 where di != 0 || dj != 0 {
                    let a = i + di, b = j + dj
                    guard a >= 0, b >= 0, a < nx, b < ny else { continue }
                    let q = b * nx + a
                    if !seen.contains(q), best < 0 || h[q] < h[best] { best = q }
                } }
                if best < 0 { break }
                k = best
            }
            if reached, path.count > 12 { for (n, q) in path.enumerated() { r[q] = min(1, max(r[q], 0.25 + 0.75 * Float(n) / Float(path.count))) } }
        }
        high = h; wet = w; river = r
        // くらしやすさ：川と海の近さ、しめりけ、低い土地
        var found: [Spot] = []
        for _ in 0..<2600 {
            let q = V(dice.range(-560, 560), dice.range(-340, 340)), a = height(q)
            guard a > 0.525, a < 0.80 else { continue }
            var near = 0.0, shore = 0.0
            for k in 0..<16 { let v = q + V(cos(Double(k) * .pi / 8), sin(Double(k) * .pi / 8)) * (k % 2 == 0 ? 9 : 18); near = max(near, Double(river[Self.index(v)])); if height(v * 1.0) < 0.5 { shore = 1 } }
            found.append(Spot(pos: q, rich: 0.15 + 0.45 * near + 0.18 * shore + 0.3 * Double(wet[Self.index(q)]) - 0.6 * max(0, a - 0.62)))
        }
        for s in found.sorted(by: { $0.rich > $1.rich }) where spots.count < 60 && !spots.contains(where: { ($0.pos - s.pos).len < 58 }) { spots.append(s) }
    }
    private static func index(_ q: V) -> Int { min(ny - 1, max(0, Int((q.y + size.y / 2) / cell))) * nx + min(nx - 1, max(0, Int((q.x + size.x / 2) / cell))) }
    func height(_ q: V) -> Double { Double(high[Self.index(q)]) }
    func land(_ q: V) -> Bool { height(q) > 0.5 }

    var alive: [Int] { towns.indices.filter { !towns[$0].gone } }
    var people: Double { towns.reduce(0) { $0 + ($1.gone ? 0 : $1.people) } }
    var nations: Int { Set(towns.filter { !$0.gone }.map(\.nation)).count }
    /// 二つの陣営
    static func side(_ nation: Int) -> Int { nation % 2 }

    @discardableResult func open(_ spot: Int, nation: Int, dice: inout Dice) -> Int {
        let s = spots[spot]
        towns.append(Town(spot: spot, pos: s.pos, rich: s.rich, seed: UInt64(dice.unit() * 1e15), nation: nation))
        return towns.count - 1
    }
    /// 近くの町から、人がうつり住む
    func spread(reach: Double, dice: inout Dice) -> Int? {
        let used = Set(towns.map(\.spot)); var best: (Int, Int, Double)?
        for (i, s) in spots.enumerated() where !used.contains(i) {
            for (j, t) in towns.enumerated() where !t.gone { let r = (t.pos - s.pos).len; if r < reach { let score = r - 90 * s.rich + dice.range(0, 40); if score < best?.2 ?? .infinity { best = (i, j, score) } } }
        }
        guard let b = best else { return nil }
        let k = open(b.0, nation: towns[b.1].nation, dice: &dice); join(b.1, k); return k
    }
    func join(_ a: Int, _ b: Int) {
        guard a != b, !roads.contains(where: { ($0.a == a && $0.b == b) || ($0.a == b && $0.b == a) }) else { return }
        let p = towns[a].pos, v = towns[b].pos - p
        roads.append(Road(a: a, b: b, sea: (1..<10).filter { !land(p + v * Double($0) / 10) }.count > 3))
    }
    /// 人口は、養える数に近づいていく。total は世界で養える数（億人）
    func grow(_ dt: Double, total: Double, rate: Double = 0.7) {
        let sum = spots.reduce(0) { $0 + $1.rich }
        for i in towns.indices {
            towns[i].age += dt
            guard !towns[i].gone else { continue }
            let cap = max(0.0005, total * towns[i].rich / sum * (1 - 0.6 * towns[i].hurt)), n = towns[i].people
            towns[i].people = max(0.0002, n + rate * dt * (n < cap ? n * (1 - n / cap) + cap * 0.02 : (cap - n) * 0.5))
        }
        for i in roads.indices { roads[i].age += dt }
        for i in scars.indices { scars[i].age += dt }
    }
}

/// ほんものの、小さなニューラルネット。場所（x, y）から、陸か海かをあてる
struct Brain {
    static let inputs = 14, hidden = 18
    private(set) var a: [Float], b: [Float], c: [Float], score = 0.5
    private var ga: [Float], gb: [Float], gc: [Float]
    init(dice: inout Dice) {
        func w(_ n: Int, _ s: Double) -> [Float] { (0..<n).map { _ in Float(dice.range(-s, s)) } }
        a = w((Self.inputs + 1) * Self.hidden, 0.45); b = w((Self.hidden + 1) * Self.hidden, 0.40); c = w(Self.hidden + 1, 0.4)
        ga = a.map { _ in 0 }; gb = b.map { _ in 0 }; gc = c.map { _ in 0 }
    }
    static func features(_ q: V) -> [Float] {
        let x = Float(q.x / 400), y = Float(q.y / 400)
        return [x, y, sin(2 * x), cos(2 * x), sin(2 * y), cos(2 * y), sin(4 * x), cos(4 * x), sin(4 * y), cos(4 * y), sin(4 * x + 4 * y), cos(4 * x + 4 * y), sin(4 * x - 4 * y), cos(4 * x - 4 * y)]
    }
    private func layer(_ x: [Float], _ w: [Float]) -> [Float] {
        let n = x.count + 1
        return (0..<Self.hidden).map { j in var s = w[j * n + x.count]; for i in x.indices { s += w[j * n + i] * x[i] }; return tanh(s) }
    }
    func guess(_ x: [Float]) -> Float { let u = layer(x, a), v = layer(u, b); var s = c[Self.hidden]; for i in v.indices { s += c[i] * v[i] }; return 1 / (1 + exp(-s)) }
    /// ひとつの場所の答えを見て、まちがいのぶんだけ、つながりを直す
    mutating func learn(_ x: [Float], _ y: Float, rate: Float) {
        let H = Self.hidden, u = layer(x, a), v = layer(u, b)
        var s = c[H]; for i in v.indices { s += c[i] * v[i] }
        let o = 1 / (1 + exp(-s)), e = o - y
        score += ((abs(e) < 0.5 ? 1 : 0) - score) * 0.0015
        let dv = (0..<H).map { e * c[$0] * (1 - v[$0] * v[$0]) }
        var du = [Float](repeating: 0, count: H)
        for j in 0..<H { for i in 0..<H { du[i] += dv[j] * b[j * (H + 1) + i] } }
        for i in 0..<H { du[i] *= 1 - u[i] * u[i] }
        let m: Float = 0.9
        for i in 0..<H { gc[i] = m * gc[i] + e * v[i]; c[i] -= rate * gc[i] }
        gc[H] = m * gc[H] + e; c[H] -= rate * gc[H]
        for j in 0..<H {
            let k = j * (H + 1), l = j * (Self.inputs + 1)
            for i in 0..<H { gb[k + i] = m * gb[k + i] + dv[j] * u[i]; b[k + i] -= rate * gb[k + i] }
            gb[k + H] = m * gb[k + H] + dv[j]; b[k + H] -= rate * gb[k + H]
            for i in x.indices { ga[l + i] = m * ga[l + i] + du[j] * x[i]; a[l + i] -= rate * ga[l + i] }
            ga[l + Self.inputs] = m * ga[l + Self.inputs] + du[j]; a[l + Self.inputs] -= rate * ga[l + Self.inputs]
        }
    }
}
