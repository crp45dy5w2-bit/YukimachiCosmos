import SwiftUI

/// 玉をならべた、原子と分子の絵
struct Portrait: View {
    let matter: Matter
    var body: some View {
        Canvas { c, s in
            let r = matter.shape.count == 1 ? min(s.width, s.height) * 0.27 : min(s.width, s.height) * 0.17, o = CGPoint(x: s.width / 2, y: s.height / 2), step = r * 1.32
            for (e, x, y) in matter.shape.sorted(by: { $0.0.radius > $1.0.radius }) {
                let k = r * (matter.shape.count == 1 ? 1 : 0.55 + 0.045 * e.radius), p = CGPoint(x: o.x + x * step, y: o.y - y * step), t = e.tint, b = CGRect(x: p.x - k, y: p.y - k, width: k * 2, height: k * 2)
                func col(_ m: Double) -> Color { Color(red: min(1, Double(t.x) * m), green: min(1, Double(t.y) * m), blue: min(1, Double(t.z) * m)) }
                c.fill(Path(ellipseIn: b.insetBy(dx: -k * 0.35, dy: -k * 0.35)), with: .radialGradient(Gradient(colors: [col(1).opacity(0.35), .clear]), center: p, startRadius: k * 0.7, endRadius: k * 1.35))
                c.fill(Path(ellipseIn: b), with: .radialGradient(Gradient(colors: [col(1.5), col(0.95), col(0.42)]), center: CGPoint(x: p.x - k * 0.35, y: p.y - k * 0.4), startRadius: 0, endRadius: k * 1.6))
                let light = t.x * 0.3 + t.y * 0.6 + t.z * 0.1 > 0.58
                c.draw(Text(e.symbol).font(.system(size: k * 0.85, weight: .semibold)).foregroundStyle(light ? Color(red: 0.06, green: 0.09, blue: 0.16) : .white), at: p)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 物質の図鑑
struct BookView: View {
    let store: CosmosStore
    @ObservedObject var pulse: Signal
    @Binding var picked: String?
    let back: () -> Void

    var body: some View {
        let found = store.cosmos.found
        VStack(alignment: .leading, spacing: 14) {
            header("物質の図鑑", "見つけたもの \(found.count) / \(Matter.all.count)", back)
            if let m = picked.flatMap({ Matter.table[$0] }), let t = found[m.id] { detail(m, t) } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        PeriodicTable(found: found) { picked = $0 }
                        shelf("素粒子と、陽子・中性子", Matter.all.filter { $0.sort == .particle }, found)
                        shelf("分子", Matter.all.filter { $0.sort == .molecule }, found)
                    }.padding(1)
                }
            }
        }
    }
    private func shelf(_ n: String, _ list: [Matter], _ found: [String: Double]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(n).font(.ink(13)).foregroundStyle(Ink.sub)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
                ForEach(list) { m in
                    if let t = found[m.id] {
                        Button { picked = m.id } label: {
                            VStack(spacing: 3) {
                                Portrait(matter: m).frame(height: 84)
                                Text(m.name).font(.ink(12, .medium)).lineLimit(1).minimumScaleFactor(0.7)
                                Text(Sky.ageText(t)).font(.ink(10)).foregroundStyle(Ink.sub)
                            }
                            .foregroundStyle(Ink.main).padding(8).frame(maxWidth: .infinity).contentShape(Rectangle())
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.line))
                        }.buttonStyle(.plain).focusable(false)
                    } else {
                        VStack(spacing: 3) {
                            Text("？").font(.ink(26)).frame(height: 84)
                            Text("まだない").font(.ink(12)); Text(" ").font(.ink(10))
                        }
                        .foregroundStyle(Ink.sub.opacity(0.55)).padding(8).frame(maxWidth: .infinity)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.line.opacity(0.5)))
                    }
                }
            }
        }
    }
    private func fact(_ n: String, _ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) { Text(n).font(.ink(12)).foregroundStyle(Ink.sub).frame(width: 78, alignment: .leading); Text(s).font(.ink(13)).fixedSize(horizontal: false, vertical: true) }
    }
    private func detail(_ m: Matter, _ t: Double) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { picked = nil } label: { Label("図鑑にもどる", systemImage: "chevron.left").font(.ink(12)).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).foregroundStyle(Ink.sub)
            HStack(alignment: .top, spacing: 26) {
                Portrait(matter: m).frame(width: 250, height: 250).overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.line))
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) { Text(m.name).font(.system(size: 25, design: .serif)); Text(m.formula).font(.system(size: 18, design: .serif)).foregroundStyle(Ink.glow) }
                    Text("この宇宙では、誕生から \(Sky.ageText(t)) で見つかった").font(.ink(12)).foregroundStyle(Ink.sub)
                    if m.sort == .element {
                        let e = m.shape[0].0
                        fact("原子番号", "\(e.z)"); fact("原子量", e.info.weight); fact("なかま", e.family.rawValue); fact("おもな生まれ", e.origin.text)
                    }
                    Text(m.about).font(.ink(14)).lineSpacing(5).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 420, alignment: .leading)
                }
            }
            Spacer(minLength: 0)
        }.foregroundStyle(Ink.main).frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor func header(_ t: String, _ s: String, _ back: @escaping () -> Void) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 14) {
        Text(t).font(.ink(20, .medium)).foregroundStyle(Ink.main)
        Text(s).font(.ink(12)).foregroundStyle(Ink.sub)
        Spacer()
        Button(action: back) { Label("宇宙にもどる", systemImage: "xmark").font(.ink(12)).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).foregroundStyle(Ink.main).help("esc")
    }
}

/// 宇宙の年表。章の名前を押すと、そこから見られる
struct DiaryView: View {
    let store: CosmosStore
    @ObservedObject var pulse: Signal
    let back: () -> Void
    let jump: (Era) -> Void
    var body: some View {
        let news = store.cosmos.news, now = store.cosmos.era
        VStack(alignment: .leading, spacing: 14) {
            header("宇宙の年表", "章の名前を押すと、そこから見る", back)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Era.allCases, id: \.self) { e in
                        HStack(alignment: .top, spacing: 18) {
                            Text(e.alive ? Sky.ago(e.clock(0)) : Sky.ageText(e.clock(0))).font(.ink(12)).foregroundStyle(Ink.sub).frame(width: 96, alignment: .trailing).padding(.top, 2)
                            VStack(alignment: .leading, spacing: 7) {
                                Button { jump(e) } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(store.cosmos.name(e)).font(.ink(15, .medium)).foregroundStyle(e == now ? Ink.glow : e.rawValue < now.rawValue ? Ink.main : Ink.sub)
                                        Text(store.cosmos.note(e)).font(.ink(12)).foregroundStyle(Ink.sub)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).focusable(false).help("この章から見る")
                                ForEach(news.filter { $0.era == e && $0.sort != .era }) { n in
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(e.alive ? Sky.ago(n.clock) : Sky.ageText(n.clock)).font(.ink(11)).foregroundStyle(Ink.sub).frame(width: 76, alignment: .trailing)
                                        Text(n.text).font(.ink(12)).foregroundStyle(n.sort == .born ? Ink.glow : Ink.main)
                                    }
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }.padding(.vertical, 4)
            }
        }
    }
}
