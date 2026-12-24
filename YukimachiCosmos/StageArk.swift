import Foundation

/// 進化した文明の船。まんなかに超知能、まわりの輪に、いきものたちの庭
extension Stage {
    /// squeeze が 1 になると、ひとつの点までちぢむ
    func ark(_ d: inout Drawing, _ at: V, _ size: Double, way: V = .zero, thrust: Double = 0, glow: Double = 1, squeeze: Double = 0, _ alpha: Double = 1) {
        let r = size * (1 - squeeze), k = Float(alpha), one: SIMD3<Float> = [1, 0.90, 0.74]
        guard alpha > 0.01 else { return }
        if thrust > 0.01 { for j in 1..<22 { let u = Double(j) / 22; d.add(.glow, at - way * (size * 0.5 + u * size * 5.5 * thrust), size * (0.42 - 0.30 * u), [0.80, 0.66, 1], Float((1 - u) * 0.55 * thrust) * k) } }
        d.add(.glow, at, r * 2.7 + 12, one * SIMD3(0.9, 0.8, 0.7), Float(0.17 * glow) * k)
        if r > 2 {
            d.add(.orbit, at, r, [0.92, 0.84, 1], 0.20 * k, a: 0.36); d.add(.orbit, at, r * 1.16, [0.80, 0.72, 1], 0.42 * k, a: 0.36)
            // 庭。森のみどり、海のあお、町の灯り
            let garden: [SIMD3<Float>] = [[0.16, 0.95, 0.34], [0.22, 0.85, 0.30], [0.16, 0.46, 1], [1, 0.66, 0.26]]
            for i in 0..<78 { let a = Double(i) / 78 * 6.283 * 3 + t * 0.35 + squeeze * squeeze * 9, w = [1.06, 0.95, 0.84][i % 3]; d.add(.glow, at + V(cos(a), sin(a) * 0.36) * r * w, max(3, size * 0.085), garden[(i / 5) % 4], 0.9 * k) }
            let n = 60, s = (sin(t * 0.6), cos(t * 0.6))
            for i in 0..<n {
                let y = 1 - 2 * (Double(i) + 0.5) / Double(n), q = (1 - y * y).squareRoot(), a = Double(i) * 2.399963, x = cos(a) * q, z = sin(a) * q, u = x * s.1 + z * s.0, w = -x * s.0 + z * s.1
                d.add(.glow, at + V(u, y) * r * 0.50, max(1.8, size * (0.05 + 0.03 * w)), one, Float(0.45 + 0.45 * (w + 1) / 2) * k)
            }
        }
        d.add(.star, at, max(9, r * 0.42) * (0.7 + 0.3 * glow), one, Float(min(1, 0.7 * glow)) * k); d.add(.glow, at, max(7, r * 0.2), [1, 1, 1], Float(min(1, 0.6 * glow)) * k)
    }
}
