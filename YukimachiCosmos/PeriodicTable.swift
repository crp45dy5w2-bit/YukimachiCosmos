import SwiftUI

/// 図鑑の周期表。生まれた元素に色がつき、押すとくわしく見られる
struct PeriodicTable: View {
    let found: [String: Double]
    let pick: (String) -> Void
    var body: some View {
        let grid = Dictionary(uniqueKeysWithValues: El.elements.map { ($0.place.row * 18 + $0.place.column, $0) })
        VStack(alignment: .leading, spacing: 8) {
            Text("元素　\(El.elements.filter { found[$0.symbol] != nil }.count) / \(El.count)").font(.ink(13)).foregroundStyle(Ink.sub)
            VStack(spacing: 3) {
                ForEach(0..<9, id: \.self) { r in
                    HStack(spacing: 3) {
                        ForEach(0..<18, id: \.self) { c in
                            if let e = grid[r * 18 + c] { cell(e) }
                            else if c == 2, r == 5 || r == 6 { Text(r == 5 ? "57–71" : "89–103").font(.ink(9)).foregroundStyle(Ink.sub).frame(maxWidth: .infinity).frame(height: 46) }
                            else { Color.clear.frame(maxWidth: .infinity).frame(height: 46) }
                        }
                    }.padding(.top, r == 7 ? 8 : 0)
                }
            }
        }
    }
    @ViewBuilder private func cell(_ e: El) -> some View {
        let on = found[e.symbol] != nil, tint = Ink.of(e)
        let face = VStack(spacing: 0) {
            Text("\(e.z)").font(.ink(8)).foregroundStyle(on ? Ink.sub : Ink.sub.opacity(0.5))
            Text(on ? e.symbol : "・").font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? tint : Ink.sub.opacity(0.4))
            Text(on ? e.info.name : " ").font(.system(size: 8)).foregroundStyle(Ink.main.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.55)
        }
        .padding(.horizontal, 1).frame(maxWidth: .infinity).frame(height: 46)
        .background(on ? tint.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(on ? tint.opacity(0.45) : Ink.line.opacity(0.5)))
        if on {
            Button { pick(e.symbol) } label: { face.contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).help(e.info.name).accessibilityLabel(e.info.name)
        } else { face.accessibilityLabel("\(e.z) 番、まだない") }
    }
}

/// 宇宙のすみに出す、小さな周期表。元素が生まれるたびに、升目に色がつく
struct MiniTable: View {
    let store: CosmosStore
    @ObservedObject var pulse: Signal
    var body: some View {
        let c = store.cosmos, on = c.stage.table
        VStack(alignment: .leading, spacing: 5) {
            Text("元素　\(c.elements) / \(El.count)").font(.ink(11)).foregroundStyle(Ink.main.opacity(0.85))
            Canvas { g, s in
                let w = s.width / 18, h = (s.height - 4) / 9
                for e in El.elements {
                    let q = e.place, b = CGRect(x: Double(q.column) * w, y: Double(q.row) * h + (q.row > 6 ? 4 : 0), width: w - 1.5, height: h - 1.5), lit = c.found[e.symbol] != nil
                    let box = Path(roundedRect: b, cornerRadius: 1.5)
                    if lit { g.fill(box, with: .color(Ink.of(e).opacity(0.9))) } else { g.fill(box, with: .color(Ink.main.opacity(0.10))) }
                }
            }.frame(width: 234, height: 112)
        }
        .padding(9).background(Ink.deep.opacity(0.55), in: RoundedRectangle(cornerRadius: 7))
        .opacity(on ? 1 : 0).animation(.easeInOut(duration: 0.8), value: on).allowsHitTesting(false)
        .accessibilityElement().accessibilityLabel("生まれた元素").accessibilityValue("\(c.elements)").accessibilityHidden(!on)
    }
}
