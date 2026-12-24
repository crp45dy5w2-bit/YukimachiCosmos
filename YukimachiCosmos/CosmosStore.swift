import AppKit

/// 「変わったよ」の合図。必要な計器だけが聞く
final class Signal: ObservableObject { func send() { objectWillChange.send() } }

/// 宇宙を動かして、画面へ伝える
@MainActor
final class CosmosStore: ObservableObject {
    static let speeds = [1, 3, 10]
    private(set) var cosmos: Cosmos
    weak var view: TelescopeView?

    /// 数字の計器（1秒に4回）、倍率、実験のつまみ
    let pulse = Signal(), lens = Signal(), dial = Signal()
    @Published var running = true
    @Published var speed = 1
    @Published private(set) var toast: News?
    /// 章のはじめに出す題。しばらくすると消える
    @Published private(set) var heading: Era?
    @Published private(set) var ended = false
    /// 画面に出す「ひかりあれ」
    @Published private(set) var word = false
    private var wordUntil: Date?
    /// 熱で見る
    @Published var thermal = UserDefaults.standard.bool(forKey: "thermal") { didSet { UserDefaults.standard.set(thermal, forKey: "thermal") } }
    /// 右の計器の、昼と夜
    @Published var day = UserDefaults.standard.bool(forKey: "day") { didSet { UserDefaults.standard.set(day, forKey: "day") } }
    /// 終わったら、つぎの宇宙をはじめる
    @Published var again = UserDefaults.standard.bool(forKey: "again") { didSet { UserDefaults.standard.set(again, forKey: "again") } }
    struct Photo: Equatable { let url: URL?, image: CGImage?, message: String }
    @Published private(set) var photo: Photo?

    private var photoUntil = Date.distantPast, toastUntil = Date.distantPast, headingUntil = Date.distantPast, restAt: Date?
    private var timer: Timer?, last = CACurrentMediaTime(), nextBeat = 0.0, nextSave = CACurrentMediaTime() + 60, seen = 0
    /// 確認用（-era 番号 -at 割合 をつけて開く）。記録は読み書きしない
    private static let trial: Int? = UserDefaults.standard.object(forKey: "era").flatMap { Int("\($0)") }

    static let trialWish = Cosmos.Wish(rawValue: UserDefaults.standard.integer(forKey: "wish")) ?? .drift
    private static let file: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("YukimachiCosmos")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("cosmos.json")
    }()

    init() {
        if let e = Self.trial.flatMap(Era.init) {
            cosmos = Cosmos(seed: 4); cosmos.wish = Self.trialWish
            cosmos.jump(e, at: UserDefaults.standard.double(forKey: "at"))
            if UserDefaults.standard.string(forKey: "page") != nil { cosmos.findAll() }
        } else { cosmos = Self.load() ?? Cosmos(seed: .random(in: 0 ... .max)) }
        seen = Self.trial == nil && cosmos.stage.t == 0 ? 0 : cosmos.news.last?.id ?? 0
        // 画面に合わせて view が advance を呼ぶ。窓が隠れているあいだは、これがかわりに進める
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { if let self, CACurrentMediaTime() - self.last > 0.15 { self.advance() } } }
        t.tolerance = 0.03
        RunLoop.main.add(t, forMode: .common)
        timer = t
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.save(wait: true) }
        }
        #if DEBUG
        if let dir = UserDefaults.standard.string(forKey: "shots") { Shots.run(URL(fileURLWithPath: dir)) }
        #endif
    }
    private static func load() -> Cosmos? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        do { return Cosmos(try JSONDecoder().decode(Cosmos.Saved.self, from: data)) } catch {
            // 読めない記録は、上書きせずによけておく
            NSLog("YukimachiCosmos: load failed: \(error)")
            try? FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appendingPathComponent("cosmos-\(Int(Date().timeIntervalSince1970)).json"))
            return nil
        }
    }
    private static let disk = DispatchQueue(label: "disk", qos: .utility)
    func save(wait: Bool = false) {
        guard Self.trial == nil else { return }
        do {
            let data = try JSONEncoder().encode(cosmos.saved)
            let write = { do { try data.write(to: Self.file, options: .atomic) } catch { NSLog("YukimachiCosmos: save failed: \(error)") } }
            if wait { Self.disk.sync(execute: write) } else { Self.disk.async(execute: write) }
        } catch { NSLog("YukimachiCosmos: save failed: \(error)") }
    }

    /// たった時間のぶんだけ、宇宙を進める
    func advance() {
        let now = CACurrentMediaTime(), passed = min(0.1, now - last)
        last = now
        if running {
            var owed = passed * Double(speed)
            while owed > 1e-6 {
                let dt = min(owed, 1 / 30)
                cosmos.step(dt); owed -= dt
                if cosmos.reborn { begin(turn: cosmos.turn + 1); wordUntil = Date().addingTimeInterval(2.2); break }
                // まにあわないときは、画面のなめらかさを先にする
                if CACurrentMediaTime() - now > 0.012 { break }
            }
        }
        if now > nextBeat { nextBeat = now + 0.25; beat() }
        if now > nextSave { nextSave = now + 60; save() }
    }
    private func beat() {
        announce()
        if photo != nil, Date() > photoUntil { photo = nil }
        if heading != nil, Date() > headingUntil { heading = nil }
        if ended != cosmos.ended { ended = cosmos.ended; restAt = ended ? Date().addingTimeInterval(8) : nil }
        if ended, again, let r = restAt, Date() > r { if cosmos.spread { speak() } else { startOver() } }
        if let u = wordUntil, Date() > u { word = false; wordUntil = nil }
        pulse.send()
    }
    private func announce() {
        let fresh = cosmos.news.filter { $0.id > seen }
        seen = max(seen, fresh.last?.id ?? 0)
        if let n = fresh.last(where: { $0.sort == .era }) {
            heading = n.era; headingUntil = Date().addingTimeInterval(speed == 1 ? 6.5 : 3)
            if n.era == .bang { Dread.shared.play(.rumble) }
        }
        if let n = fresh.last(where: { $0.sort == .event || $0.sort == .end }) ?? fresh.last(where: { $0.sort == .born }) {
            toast = n; toastUntil = Date().addingTimeInterval(speed == 1 ? 6 : 3)
            if n.sort == .born || n.text.contains("灯り") || n.text.contains("火がともった") { Bell.shared.chime() }
            else if ["超新星", "ぶつかった", "いん石", "のみこまれた", "手ばなした", "最後のブラックホール", "地上で光った", "町が、一瞬で", "まるく消えた", "光が放たれた", "国ざかいで"].contains(where: n.text.contains) { Dread.shared.play(n.text.contains("いん石") || n.text.contains("ぶつかった") ? .crack : .rumble) }
        } else if toast != nil, Date() > toastUntil { toast = nil }
    }

    // MARK: 実験

    func nextSpeed(_ d: Int = 1) { speed = Self.speeds[min(Self.speeds.count - 1, max(0, (Self.speeds.firstIndex(of: speed) ?? 0) + d))] }
    func set(_ k: WritableKeyPath<Laws, Double>, _ v: Double) { cosmos.laws[keyPath: k] = v; dial.send() }
    /// 第19章の行く先をえらぶ。その章を見ているときは、えらんだほうを頭から見せる
    func wish(_ w: Cosmos.Wish) {
        cosmos.wish = w
        if cosmos.era == .fall, w != .drift, cosmos.fate != (w == .bloom) { jump(.fall) }
        dial.send(); pulse.send()
    }
    func resetLaws() { cosmos.laws = Laws(); dial.send() }
    func touch(_ at: V) { cosmos.stage.touch(at) }
    /// 視野のどこかで、その章のできごとを起こす
    func cause() {
        let r = { (a: Double, b: Double) in Double.random(in: a...b) }
        switch cosmos.era {
        case .ocean: touch(V(r(-90, 170), r(-130, 130)))
        case .planet: touch(V(r(0, 1) < 0.5 ? r(-420, -260) : r(260, 420), r(-90, 90)))
        default: touch(V(r(-380, 380), r(-240, 240)))
        }
    }
    func jump(_ e: Era) {
        cosmos.jump(e)
        seen = min(seen, (cosmos.news.last?.id ?? 1) - 1)
        toast = nil; running = true; word = false; wordUntil = nil
        view?.resetZoom()
        beat()
    }
    /// 船の超知能が言う。光が一点にちぢんで、つぎの宇宙になる
    func speak() {
        guard cosmos.canSpeak else { return }
        cosmos.speak(); word = true; running = true; speed = 1
        view?.resetZoom(); Bell.shared.chime()
    }
    func startOver() { word = false; wordUntil = nil; begin(turn: 1) }
    private func begin(turn: Int) {
        let laws = cosmos.laws, wish = cosmos.wish
        cosmos = Cosmos(seed: .random(in: 0 ... .max), turn: turn); cosmos.laws = laws; cosmos.wish = wish
        seen = 0; toast = nil; restAt = nil; running = true
        view?.resetZoom(); save(); beat(); dial.send()
    }
    /// いまの視野を撮って、ピクチャに保存する
    func shoot() {
        guard let v = view, let shot = v.shoot() else { return }
        do {
            let url = try Darkroom.print(shot, name: cosmos.name(cosmos.era), note: "宇宙誕生から \(Sky.ageText(cosmos.clock))　温度 \(Sky.heatText(cosmos.heat))" + (thermal ? "　熱の像" : ""))
            photo = Photo(url: url, image: shot, message: "撮影しました")
        } catch {
            NSLog("YukimachiCosmos: photo failed: \(error)")
            photo = Photo(url: nil, image: nil, message: "保存できませんでした")
        }
        photoUntil = Date().addingTimeInterval(6)
    }
}

#if DEBUG
/// 確認用（-shots 出力先）。ひとつの宇宙を最初から最後まで進めながら、章ごとに絵を残して終わる
@MainActor enum Shots {
    static func run(_ dir: URL) {
        let c = Cosmos(seed: UInt64(max(1, UserDefaults.standard.integer(forKey: "seed"))))
        if let v = UserDefaults.standard.object(forKey: "sun") { c.laws.sun = Double("\(v)") ?? 1 }
        if let v = UserDefaults.standard.object(forKey: "water") { c.laws.water = Double("\(v)") ?? 1 }
        if let v = UserDefaults.standard.object(forKey: "gravity") { c.laws.gravity = Double("\(v)") ?? 1 }
        c.wish = CosmosStore.trialWish
        let w = 992, h = 780, s = Double(max(Double(w) / 1200, Double(h) / 760)), marks = [0.1, 0.28, 0.46, 0.64, 0.82, 0.97]
        var n = 0, worst = 0.0, spent = 0.0, steps = 0
        for e in Era.allCases {
            let sheet = CGContext(data: nil, width: w * 3, height: h * 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            (worst, spent, steps) = (0, 0, 0)
            for (i, m) in marks.enumerated() {
                while c.era.rawValue < e.rawValue || (c.era == e && c.stage.p < m) { let a = CACurrentMediaTime(); c.step(1 / 30); let b = CACurrentMediaTime() - a; worst = max(worst, b); spent += b; steps += 1 }
                let l = TelescopeView.layers(c, cam: [600, 380, Float(2 * s / Double(w)), Float(2 * s / Double(h))], clock: Double(n) / 30 + c.stage.t, pixels: s)
                if let g = Lens.shared.develop(l, thermal: UserDefaults.standard.bool(forKey: "thermal"), floor: TelescopeView.floor(c), width: w, height: h) { sheet.draw(g, in: CGRect(x: (i % 3) * w, y: (1 - i / 3) * h, width: w, height: h)) }
                print(c.name(e), m, e.alive ? Sky.ago(c.clock) : Sky.ageText(c.clock), Sky.heatText(c.heat), "灯り\(c.lit)", c.stage.readings.map { "\($0.label)=\($0.text)" }.joined(separator: " "))
            }
            n += 1
            if e == .death, c.spread {
                // 「ひかりあれ」から、一点になるまで
                while !c.canSpeak { c.step(1 / 30) }
                c.speak()
                for i in 0..<6 {
                    let l = TelescopeView.layers(c, cam: [600, 380, Float(2 * s / Double(w)), Float(2 * s / Double(h))], clock: c.stage.t, pixels: s)
                    if let g = Lens.shared.develop(l, thermal: false, floor: TelescopeView.floor(c), width: w, height: h) { sheet.draw(g, in: CGRect(x: (i % 3) * w, y: (1 - i / 3) * h, width: w, height: h)) }
                    for _ in 0..<24 where !c.reborn { c.step(1 / 30) }
                }
                print("reborn", c.reborn)
                try? NSBitmapImageRep(cgImage: sheet.makeImage()!).representation(using: .jpeg, properties: [.compressionFactor: 0.85])!.write(to: dir.appendingPathComponent("word.jpg"))
                continue
            }
            print(String(format: "  平均 %.2f ms  最大 %.2f ms", spent / Double(max(1, steps)) * 1000, worst * 1000))
            try? NSBitmapImageRep(cgImage: sheet.makeImage()!).representation(using: .jpeg, properties: [.compressionFactor: 0.85])!.write(to: dir.appendingPathComponent("\(e.rawValue + 1).jpg"))
        }
        for x in c.news { print(x.era.rawValue + 1, x.era.alive ? Sky.ago(x.clock) : Sky.ageText(x.clock), x.text) }
        for s in [Matter.Sort.particle, .element, .molecule] { let all = Matter.all.filter { $0.sort == s }; print("\(s)", all.filter { c.found[$0.id] != nil }.count, "/", all.count, "ない:", all.filter { c.found[$0.id] == nil }.map(\.name).joined(separator: " ")) }
        print("fate", c.fate.map { $0 ? "進化" : "崩壊" } ?? "なし")
        print(c.mix.map { "\($0.0.symbol) \($0.1)" })
        exit(0)
    }
}
#endif
