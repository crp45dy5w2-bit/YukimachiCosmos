import SwiftUI

@main
struct YukimachiCosmosApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    var body: some Scene {
        Window("Yukimachi cosmos.", id: "main") {
            CosmosScreen().frame(minWidth: 960, minHeight: 680).preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 780)
    }
}
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// 計器の色と文字
enum Ink {
    static let deep = Color(red: 0.022, green: 0.028, blue: 0.058)
    static let main = Color(red: 0.91, green: 0.93, blue: 0.98)
    static let sub = Color(red: 0.62, green: 0.67, blue: 0.79)
    static let line = Color(red: 0.62, green: 0.70, blue: 0.95).opacity(0.22)
    static let glow = Color(red: 1.0, green: 0.82, blue: 0.52)
    static func of(_ e: El) -> Color { let t = e == .C ? SIMD3<Float>(0.62, 0.68, 0.78) : e.tint; return Color(red: Double(t.x), green: Double(t.y), blue: Double(t.z)) }
    /// 温度（K の対数）の色
    static func of(heat k: Double) -> Color {
        let s: [(Double, Double, Double, Double)] = [(-30, 0.20, 0.22, 0.42), (-3, 0.30, 0.33, 0.62), (0.5, 0.52, 0.40, 0.72), (2, 0.86, 0.32, 0.34), (3.5, 1, 0.52, 0.28), (4.5, 1, 0.86, 0.62), (10, 0.78, 0.88, 1), (32, 0.96, 0.98, 1)]
        let i = max(1, s.firstIndex { $0.0 >= k } ?? s.count - 1), a = s[i - 1], b = s[i], t = min(1, max(0, (k - a.0) / (b.0 - a.0)))
        return Color(red: a.1 + (b.1 - a.1) * t, green: a.2 + (b.2 - a.2) * t, blue: a.3 + (b.3 - a.3) * t)
    }
}
extension Font {
    static func ink(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w).monospacedDigit() }
}

enum Page { case lens, book, diary }

struct CosmosScreen: View {
    @StateObject private var store = CosmosStore()
    @AppStorage(Bell.mutedKey) private var muted = false
    @State private var page = Page.lens
    @State private var picked: String?
    @State private var asking = false
    /// 宇宙だけを、画面いっぱいに見る
    @State private var theater = false
    @State private var awake = true
    @State private var stirred = Date()
    private var panel: CGFloat { theater ? 0 : 288 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            Telescope(store: store, panel: panel, covered: page != .lens)
            HStack(spacing: 0) {
                ZStack {
                    if page == .lens { lensInfo } else {
                        Ink.deep.opacity(0.97).contentShape(Rectangle())
                        Group {
                            if page == .book { BookView(store: store, pulse: store.pulse, picked: $picked, back: { page = .lens }) }
                            else { DiaryView(store: store, pulse: store.pulse, back: { page = .lens }) { store.jump($0); page = .lens } }
                        }
                        .padding(.top, 40).padding([.horizontal, .bottom], 22)
                    }
                }
                if !theater { Gauges(store: store).frame(width: panel).environment(\.frost, Frost(day: store.day)).environment(\.colorScheme, store.day ? .light : .dark) }
            }
            keys
        }
        .ignoresSafeArea()
        #if DEBUG
        .onAppear { switch UserDefaults.standard.string(forKey: "page") { case "book": page = .book; case "diary": page = .diary; default: break } }
        #endif
        .onReceive(NotificationCenter.default.publisher(for: Theater.touched)) { _ in stir() }
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { now in
            guard theater, awake, page == .lens, !asking, now.timeIntervalSince(stirred) > 2.5 else { return }
            awake = false
            NSCursor.setHiddenUntilMouseMoves(true)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in store.view?.window.map(Theater.leave) }
        .alert("新しい宇宙をはじめる？", isPresented: $asking) {
            Button("はじめる", role: .destructive) { store.startOver(); page = .lens; picked = nil }
            Button("やめる", role: .cancel) {}
        } message: { Text("いまの宇宙と、図鑑・年表の記録はすべて消えます。") }
    }

    private func stir() { stirred = Date(); if !awake { awake = true } }
    private func toggleTheater() {
        stir()
        guard let w = store.view?.window else { return }
        // macOS の全画面からは、先に出てもらう
        if !theater, w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil); return }
        theater.toggle()
        if theater { page = .lens; picked = nil; Theater.enter(w) } else { Theater.leave(w) }
    }

    private var lensInfo: some View {
        ZStack {
            VStack(spacing: 10) {
                if let e = store.heading { Banner(era: e, name: store.cosmos.name(e), note: store.cosmos.note(e)).transition(.opacity) }
                if let n = store.toast {
                    Text(n.text).font(.ink(12)).foregroundStyle(n.sort == .born ? Ink.glow : Ink.main)
                        .padding(.horizontal, 14).padding(.vertical, 7).background(Ink.deep.opacity(0.72), in: RoundedRectangle(cornerRadius: 6)).transition(.opacity)
                }
                Spacer()
            }
            .padding(.top, 34).animation(.easeInOut(duration: 0.5), value: store.toast?.id).animation(.easeInOut(duration: 0.8), value: store.heading).allowsHitTesting(false)
            if store.word {
                Text("ひかりあれ").font(.mincho(40)).tracking(10).foregroundStyle(.white).shadow(color: .black.opacity(0.8), radius: 8).offset(y: 150).transition(.opacity).allowsHitTesting(false)
            } else if store.ended {
                Button { if store.cosmos.spread { store.speak() } else { store.startOver() } } label: {
                    Text(store.cosmos.spread ? "ひかりあれ" : "もう一度、宇宙をはじめる").font(.mincho(15)).foregroundStyle(Ink.main.opacity(0.85)).padding(.horizontal, 22).padding(.vertical, 11)
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Ink.main.opacity(0.28))).contentShape(Rectangle())
                }.buttonStyle(.plain).focusable(false).offset(y: store.cosmos.spread ? 150 : 0).transition(.opacity)
            }
            VStack {
                Spacer()
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 12) {
                        MiniTable(store: store, pulse: store.pulse)
                        ScaleMark(store: store, lens: store.lens, pulse: store.pulse)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        if let f = store.photo { print(f).transition(.opacity) }
                        controls
                    }
                    .animation(.easeOut(duration: 0.25), value: store.photo)
                }
            }
            .padding(18).opacity(theater && !awake ? 0 : 1).allowsHitTesting(!theater || awake).animation(.easeInOut(duration: 0.35), value: awake)
        }
        .animation(.easeInOut(duration: 2), value: store.ended).animation(.easeInOut(duration: 1.4), value: store.word)
    }

    private func print(_ f: CosmosStore.Photo) -> some View {
        Button { if let u = f.url { NSWorkspace.shared.activateFileViewerSelecting([u]) } } label: {
            HStack(spacing: 10) {
                if let i = f.image { Image(decorative: i, scale: 1).resizable().scaledToFit().frame(height: 74).border(Ink.main.opacity(0.8), width: 1) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(f.message).font(.ink(12, .medium)).foregroundStyle(Ink.main)
                    if f.url != nil { Text("Finder で見る").font(.ink(11)).foregroundStyle(Ink.glow) }
                }
            }
            .padding(9).background(Ink.deep.opacity(0.9), in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
        }.buttonStyle(.plain).focusable(false)
    }

    private var controls: some View {
        HStack(spacing: 2) {
            tool("minus.magnifyingglass", "倍率を下げる") { store.view?.zoom(by: 1 / 1.5) }
            tool("plus.magnifyingglass", "倍率を上げる") { store.view?.zoom(by: 1.5) }
            Divider().frame(height: 18).padding(.horizontal, 5)
            tool("backward.end.fill", "前の章（↑）") { step(-1) }
            tool(store.running ? "pause.fill" : "play.fill", store.running ? "止める" : "動かす") { store.running.toggle() }
            tool("forward.end.fill", "次の章（↓）") { step(1) }
            Button { store.speed = CosmosStore.speeds[(CosmosStore.speeds.firstIndex(of: store.speed)! + 1) % 3] } label: {
                Text("×\(store.speed)").font(.ink(13, .medium)).frame(width: 38, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain).focusable(false).help("時間のはやさ（← →）")
            Divider().frame(height: 18).padding(.horizontal, 5)
            Button { store.thermal.toggle() } label: {
                Text("熱").font(.ink(12, .medium)).frame(width: 32, height: 24)
                    .foregroundStyle(store.thermal ? Ink.deep : Ink.main)
                    .background(store.thermal ? Ink.main : .clear, in: RoundedRectangle(cornerRadius: 5)).contentShape(Rectangle())
            }.buttonStyle(.plain).focusable(false).help("熱で見る（E）").accessibilityLabel("熱で見る").accessibilityAddTraits(store.thermal ? .isSelected : [])
            tool("camera", "いまの視野を撮影する（P）") { store.shoot() }
            Divider().frame(height: 18).padding(.horizontal, 5)
            tool("square.grid.2x2", "物質の図鑑") { picked = nil; page = .book }
            tool("list.bullet", "宇宙の年表") { page = .diary }
            tool(muted ? "speaker.slash" : "speaker.wave.2", muted ? "音を出す" : "音を消す") { muted.toggle() }
            tool("arrow.counterclockwise", "新しい宇宙をはじめる") { asking = true }
            Divider().frame(height: 18).padding(.horizontal, 5)
            tool(theater ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", theater ? "計器のある画面にもどる（F）" : "宇宙だけを全画面で見る（F）") { toggleTheater() }
        }
        .foregroundStyle(Ink.main).padding(.horizontal, 8).padding(.vertical, 3)
        .background(Ink.deep.opacity(0.8), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Ink.line))
    }
    private func step(_ d: Int) {
        // 章のはじめでなければ、まずその章の頭へもどる
        let e = store.cosmos.era, back = d < 0 && store.cosmos.stage.t > 4
        if let n = back ? e : Era(rawValue: e.rawValue + d) { store.jump(n) }
    }
    private func tool(_ icon: String, _ help: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: icon).font(.system(size: 13)).frame(width: 32, height: 30).contentShape(Rectangle()) }
            .buttonStyle(.plain).focusable(false).help(help).accessibilityLabel(help)
    }
    private var keys: some View {
        Group {
            Button("") { store.running.toggle() }.keyboardShortcut(.space, modifiers: [])
            Button("") { store.nextSpeed() }.keyboardShortcut(.rightArrow, modifiers: [])
            Button("") { store.nextSpeed(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
            Button("") { if page == .lens { step(1) } }.keyboardShortcut(.downArrow, modifiers: [])
            Button("") { if page == .lens { step(-1) } }.keyboardShortcut(.upArrow, modifiers: [])
            Button("") { toggleTheater() }.keyboardShortcut("f", modifiers: [])
            Button("") { store.thermal.toggle() }.keyboardShortcut("e", modifiers: [])
            Button("") { if page == .lens { store.shoot() } }.keyboardShortcut("p", modifiers: [])
            Button("") {
                if picked != nil, page == .book { picked = nil } else if page != .lens { page = .lens }
                else if theater { toggleTheater() } else { store.view?.resetZoom() }
            }.keyboardShortcut(.escape, modifiers: [])
        }
        .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
    }
}

/// 窓を画面いっぱいに広げる。macOS の全画面は、設定によって上にメニューバーが残るので使わない
@MainActor enum Theater {
    private static var before: (frame: NSRect, style: NSWindow.StyleMask)?
    /// マウスがさわられた合図。全画面のあいだだけ見はる
    static let touched = Notification.Name("Theater.touched")
    private static var watch: Any?
    static func enter(_ w: NSWindow) {
        guard before == nil, let screen = w.screen else { return }
        before = (w.frame, w.styleMask)
        NSApp.presentationOptions = [.autoHideMenuBar, .autoHideDock]
        w.styleMask = [.borderless, .resizable, .fullSizeContentView]
        w.setFrame(screen.frame, display: true)
        w.makeKeyAndOrderFront(nil)
        w.acceptsMouseMovedEvents = true
        watch = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .leftMouseDragged, .scrollWheel, .magnify]) { e in
            NotificationCenter.default.post(name: touched, object: nil)
            return e
        }
    }
    static func leave(_ w: NSWindow) {
        guard let b = before else { return }
        before = nil
        watch.map(NSEvent.removeMonitor); watch = nil
        w.styleMask = b.style
        w.setFrame(b.frame, display: true)
        NSApp.presentationOptions = []
        w.makeKeyAndOrderFront(nil)
    }
}

/// 章の題
struct Banner: View {
    let era: Era, name: String, note: String
    var body: some View {
        VStack(spacing: 7) {
            Text("第\(era.rawValue + 1)章").font(.mincho(12)).foregroundStyle(Ink.main.opacity(0.75))
            Text(name).font(.mincho(27)).foregroundStyle(Ink.main)
            Text(note).font(.mincho(13)).foregroundStyle(Ink.main.opacity(0.85))
        }
        .padding(.horizontal, 34).padding(.vertical, 15).background(Ink.deep.opacity(0.5), in: RoundedRectangle(cornerRadius: 10)).shadow(color: .black.opacity(0.5), radius: 5)
    }
}
/// 倍率と目盛り
struct ScaleMark: View {
    let store: CosmosStore
    @ObservedObject var lens: Signal
    @ObservedObject var pulse: Signal
    var body: some View {
        let s = Double(store.view?.scale ?? 1), z = store.view?.magnification ?? 1
        VStack(alignment: .leading, spacing: 4) {
            Text(String(format: "倍率 ×%.1f", z)).font(.ink(12))
            if let (per, unit) = store.cosmos.stage.ruler {
                // 100 単位の長さから、きりのいい目盛りをえらぶ
                let goal = per * 100 / (100 * s), base = pow(10, floor(log10(goal))), n = [5.0, 2, 1].first { $0 * base <= goal } ?? 1, v = n * base
                HStack(spacing: 6) { Rectangle().frame(width: v / per * 100 * s, height: 1.5); Text((v < 1 ? String(format: "%.1f", v) : Int(v.rounded()).formatted()) + " " + unit).font(.ink(10)) }
            }
        }
        .foregroundStyle(Ink.main.opacity(0.8)).allowsHitTesting(false)
    }
}

// MARK: - 計器

/// 計器の列。動くところだけが、それぞれ描きなおされる
struct Gauges: View {
    @Environment(\.frost) private var frost
    let store: CosmosStore
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Census(store: store, pulse: store.pulse)
            VStack(alignment: .leading, spacing: 6) {
                title("宇宙の温度")
                HeatGraph(store: store, pulse: store.pulse).frame(height: 88)
                Chapters(store: store, pulse: store.pulse)
            }
            thaw
            Subject(store: store, pulse: store.pulse)
            thaw
            Experiment(store: store, dial: store.dial, pulse: store.pulse)
            Spacer(minLength: 0)
        }
        .foregroundStyle(frost.main)
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(TownSky(store: store, pulse: store.pulse))
        .overlay(alignment: .leading) { Rectangle().fill(frost.snow.opacity(0.16)).frame(width: 1) }
    }
    /// 両はしが消える、うすい線
    private var thaw: some View { LinearGradient(colors: [.clear, frost.snow.opacity(0.22), .clear], startPoint: .leading, endPoint: .trailing).frame(height: 1) }
}
struct Title: View {
    let text: String
    @Environment(\.frost) private var frost
    var body: some View { Text(text).font(.mincho(12)).foregroundStyle(frost.sub) }
}
@MainActor func title(_ s: String) -> some View { Title(text: s) }

struct Census: View {
    @Environment(\.frost) private var frost
    @ObservedObject var store: CosmosStore
    @ObservedObject var pulse: Signal
    var body: some View {
        let c = store.cosmos, age = Sky.age(c.clock)
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(c.turn > 1 ? "\(c.turn)度目の誕生から" : "誕生から").lineLimit(1).fixedSize().font(.mincho(12)).foregroundStyle(frost.sub)
                Text(age.0).font(.mincho(28)).lineLimit(1).minimumScaleFactor(0.6)
                Text(age.1).font(.mincho(12)).foregroundStyle(frost.sub)
                Spacer(minLength: 0)
            }.frame(height: 36)
            HStack(spacing: 12) {
                Text("第\(c.era.rawValue + 1)章　\(c.name(c.era))").lineLimit(1).fixedSize()
                if c.era.alive { Text(Sky.ago(c.clock)).foregroundStyle(frost.main).lineLimit(1) }
                Spacer()
                Button { store.day.toggle() } label: { Image(systemName: store.day ? "sun.max" : "moon.stars").font(.system(size: 13)).frame(width: 26, height: 22).contentShape(Rectangle()) }
                    .buttonStyle(.plain).focusable(false).help(store.day ? "夜にする" : "昼にする").accessibilityLabel(store.day ? "夜にする" : "昼にする").padding(.trailing, -5).padding(.vertical, -4)
            }.font(.mincho(12)).foregroundStyle(frost.sub)
        }
    }
}
/// 温度の移り変わり。横は 23 の章、たては桁
struct HeatGraph: View {
    @Environment(\.frost) private var frost
    let store: CosmosStore
    @ObservedObject var pulse: Signal
    var body: some View {
        let c = store.cosmos, at = (Double(c.era.rawValue) + min(1, c.stage.p)) / Double(Era.allCases.count), day = frost.day
        Canvas { g, s in
            let y = { (k: Double) -> CGFloat in s.height * (0.96 - 0.90 * (k + 30) / 62) }
            func heat(_ i: Int) -> (Double, Double) { let q = Double(i) / 200 * Double(Era.allCases.count), e = min(Era.allCases.count - 1, Int(q)); return (Double(i) / 200, Sky.heat(Era(rawValue: e)!.clock(q - Double(e)))) }
            for i in 1..<Era.allCases.count { g.fill(Path(CGRect(x: s.width * Double(i) / Double(Era.allCases.count), y: 0, width: 0.5, height: s.height)), with: .color(frost.snow.opacity(0.14))) }
            for i in 0..<200 {
                let (a, k) = heat(i), (b, l) = heat(i + 1), past = b <= at + 0.003, tint = frost.ink(Ink.of(heat: k))
                var area = Path(); area.addLines([CGPoint(x: a * s.width, y: y(k)), CGPoint(x: b * s.width + 0.4, y: y(l)), CGPoint(x: b * s.width + 0.4, y: s.height), CGPoint(x: a * s.width, y: s.height)])
                if past { g.fill(area, with: .color(tint.opacity(day ? 0.30 : 0.34))) }
                g.stroke(Path { $0.move(to: CGPoint(x: a * s.width, y: y(k))); $0.addLine(to: CGPoint(x: b * s.width, y: y(l))) }, with: .color(past ? tint : frost.snow.opacity(0.26)), style: StrokeStyle(lineWidth: past ? 1.8 : 1, lineCap: .round))
            }
            let p = CGPoint(x: at * s.width, y: y(c.heat))
            g.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(frost.main))
            g.fill(Path(CGRect(x: 0, y: s.height - 1, width: s.width, height: 1)), with: .color(frost.snow.opacity(0.25)))
        }
        .overlay(alignment: .topTrailing) { Text(Sky.heatText(c.heat)).font(.mincho(15)).foregroundStyle(frost.main) }
        .accessibilityElement().accessibilityLabel("宇宙の温度").accessibilityValue(Sky.heatText(c.heat))
    }
}
/// 章の数だけの、小さな窓。二階建て。押すと、その章から見る
struct Chapters: View {
    @Environment(\.frost) private var frost
    let store: CosmosStore
    @ObservedObject var pulse: Signal
    var body: some View {
        let now = store.cosmos.era.rawValue
        let half = (Era.allCases.count + 1) / 2
        VStack(spacing: 0) { ForEach(0..<2, id: \.self) { floor in HStack(spacing: 0) {
            ForEach(floor == 0 ? Array(Era.allCases.prefix(half)) : Array(Era.allCases.dropFirst(half)), id: \.self) { e in
                let on = e.rawValue == now, past = e.rawValue < now
                Button { store.jump(e) } label: {
                    RoundedRectangle(cornerRadius: 1.5).fill(on ? frost.lamp : past ? frost.lamp.opacity(0.38) : frost.darkPane).frame(width: 11, height: 13)
                        .overlay { Path { p in p.move(to: CGPoint(x: 5.5, y: 0)); p.addLine(to: CGPoint(x: 5.5, y: 13)); p.move(to: CGPoint(x: 0, y: 6.5)); p.addLine(to: CGPoint(x: 11, y: 6.5)) }.stroke((frost.day ? frost.sub : frost.skyTop).opacity(0.6), lineWidth: 1) }
                        .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(frost.sub.opacity(0.6), lineWidth: 1))
                        .shadow(color: on ? frost.lamp.opacity(0.8) : .clear, radius: 5)
                        .frame(maxWidth: .infinity).frame(height: 19).contentShape(Rectangle())
                }.buttonStyle(.plain).focusable(false).help("第\(e.rawValue + 1)章　\(store.cosmos.name(e))").accessibilityLabel("第\(e.rawValue + 1)章 \(store.cosmos.name(e))").accessibilityAddTraits(on ? .isSelected : [])
            }
            if floor == 1, Era.allCases.count % 2 == 1 { Color.clear.frame(maxWidth: .infinity).frame(height: 19) }
        } } }
    }
}
/// 章ごとの計器と、宇宙の物質の割合
struct Subject: View {
    @Environment(\.frost) private var frost
    let store: CosmosStore
    @ObservedObject var pulse: Signal
    var body: some View {
        let c = store.cosmos
        VStack(alignment: .leading, spacing: 6) {
            title(c.stage.title)
            VStack(spacing: 3) { ForEach(c.stage.readings, id: \.label) { r in FrostBar(label: r.label, value: r.value, text: r.text, color: Ink.glow) } }
            title("物質の割合（重さ）").padding(.top, 3)
            VStack(spacing: 3) {
                // 少ない元素も見えるように、棒は平方根でのばす
                ForEach(c.mix, id: \.0) { e, v in FrostBar(label: name(e), value: max(0, v).squareRoot(), text: v <= 0 ? "0%" : String(format: v < 0.1 ? "%.2f%%" : "%.0f%%", v * 100), color: Ink.of(e)) }
                FrostBar(label: "乱雑さ", value: c.entropy, text: "\(Int((c.entropy * 100).rounded()))", color: frost.snow).help("エントロピー。増えるだけで、減ることはない").padding(.top, 3)
            }
        }
    }
    private func name(_ e: El) -> String { Matter.table[e.symbol]?.name ?? e.symbol }
}
struct Experiment: View {
    @Environment(\.frost) private var frost
    @ObservedObject var store: CosmosStore
    @ObservedObject var dial: Signal
    @ObservedObject var pulse: Signal
    var body: some View {
        let l = store.cosmos.laws
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                title("実験")
                Spacer()
                if l.gravity != 1 || l.expansion != 1 || l.water != 1 || l.sun != 1 { Button("もとにもどす") { store.resetLaws() }.buttonStyle(.plain).focusable(false).font(.mincho(11)).foregroundStyle(frost.sub) }
            }.frame(height: 16)
            slider("重力", \.gravity, 0.3...2, "×")
            slider("膨張", \.expansion, 0.4...2, "×")
            slider("水", \.water, 0...2, "×")
            slider("太陽", \.sun, 0.7...1.4, "×").help("太陽の重さ。重いほど明るく、星は暑くなる")
            if store.cosmos.era.human {
                HStack(spacing: 5) {
                    Text("この先").font(.mincho(12)).foregroundStyle(frost.sub).frame(width: 43, alignment: .leading)
                    ForEach(Cosmos.Wish.allCases, id: \.self) { w in
                        let on = store.cosmos.wish == w
                        Button { store.wish(w) } label: {
                            Text(w.name).font(.mincho(12)).foregroundStyle(on ? frost.main : frost.sub).padding(.horizontal, 9).padding(.vertical, 3)
                                .background(frost.snow.opacity(on ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).stroke(frost.snow.opacity(on ? 0.34 : 0.14))).contentShape(Rectangle())
                        }.buttonStyle(.plain).focusable(false).accessibilityAddTraits(on ? .isSelected : [])
                    }
                    Spacer(minLength: 0)
                }.padding(.top, 3).help("第19章の行く先。なりゆきでは、信頼が 50 以上なら進化、足りなければ崩壊へ進む")
            }
            HStack {
                Button { store.cause() } label: {
                    Text(store.cosmos.act).font(.mincho(12)).foregroundStyle(frost.main).padding(.horizontal, 11).padding(.vertical, 5)
                        .background(frost.snow.opacity(0.09), in: RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(frost.snow.opacity(0.18)))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).fixedSize().focusable(false).help("宇宙を直接押しても起こせる")
                Spacer()
                Toggle("くりかえす", isOn: $store.again).toggleStyle(WindowToggle()).font(.mincho(12)).foregroundStyle(frost.sub).focusable(false).help("終わったら、つぎの宇宙をはじめる")
            }.padding(.top, 4)
        }
    }
    private func slider(_ n: String, _ k: WritableKeyPath<Laws, Double>, _ r: ClosedRange<Double>, _ unit: String) -> some View {
        HStack(spacing: 8) {
            Text(n).font(.mincho(12)).foregroundStyle(frost.sub).frame(width: 40, alignment: .leading)
            SnowSlider(label: n, value: Binding(get: { store.cosmos.laws[keyPath: k] }, set: { v in let near = abs(v - 1) < 0.035; store.set(k, near ? 1 : v) }), range: r)
            Text(unit + String(format: "%.2f", store.cosmos.laws[keyPath: k])).font(.mincho(12)).frame(width: 48, alignment: .trailing)
        }
    }
}
