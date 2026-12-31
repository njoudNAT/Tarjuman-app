// HandSolver.swift — يستنتج دوران الكف وانثناء الأصابع من 21 نقطة ثنائية الأبعاد
import Foundation
import Dispatch

/// الأبعاد: +x يسار الشخصية (يمين الصورة)، +y فوق، +z باتجاه المشاهد
nonisolated struct HandModel {
    // 5 أصابع × 3 عظام: الإبهام ثم السبابة والوسطى والبنصر والخنصر — نفس ترتيب MediaPipe
    var base = [V3](repeating: V3(0, 0, 0), count: 5)        // بداية كل إصبع نسبةً للرسغ
    var dir = [[V3]](repeating: [], count: 5)                 // اتجاه كل عظمة في الراحة
    var seg = [[Float]](repeating: [], count: 5)              // أطوال العظام
    var flex = [V3](repeating: V3(0, 0, 0), count: 5)        // محور الانثناء نحو الكف
    var dirMiddle: V3 { base[2] }                             // من الرسغ إلى مفصل الوسطى
    var across: V3 { base[1] - base[4] }                      // من الخنصر إلى السبابة
    var f = V3(0, 1, 0), n = V3(0, 0, 1), r = V3(1, 0, 0)     // اتجاه الأصابع، وجه الكف، جهة الإبهام
}

nonisolated struct HandPose {
    var rot = Quat.id                                         // دوران الكف عن وضعية الراحة
    var a: [Float] = HandPose.relaxed                         // 4 إبهام + 4×(انثناء، مباعدة، انثناء ثاني)
    static let relaxed: [Float] = [0.12, 0, 0.20, 0.20, 0.25, 0, 0.35, 0.28, 0, 0.40, 0.32, 0, 0.42, 0.35, 0, 0.42]
    static let lo: [Float] = [-0.45, -0.60, -0.15, -0.20, -0.25, -0.28, 0, -0.25, -0.18, 0, -0.25, -0.22, 0, -0.25, -0.35, 0]
    static let hi: [Float] = [0.95, 0.60, 0.90, 1.10, 1.60, 0.28, 1.85, 1.60, 0.18, 1.85, 1.60, 0.22, 1.85, 1.60, 0.35, 1.85]

    /// دوران عظام الإصبع الثلاث نسبةً للكف
    func finger(_ m: HandModel, _ k: Int) -> (Quat, Quat, Quat) {
        if k == 0 {
            let q1 = Quat(axis: m.n, angle: a[1]) * Quat(axis: m.flex[0], angle: a[0])
            let q2 = q1 * Quat(axis: m.flex[0], angle: a[2]); return (q1, q2, q2 * Quat(axis: m.flex[0], angle: a[3]))
        }
        let i = 4 + (k - 1) * 3, q1 = Quat(axis: m.n, angle: a[i + 1]) * Quat(axis: m.flex[k], angle: a[i])
        let q2 = q1 * Quat(axis: m.flex[k], angle: a[i + 2]); return (q1, q2, q2 * Quat(axis: m.flex[k], angle: a[i + 2] * 0.62))
    }
    /// 21 نقطة بترتيب MediaPipe نسبةً للرسغ
    func points(_ m: HandModel) -> [V3] {
        var p = [V3](repeating: V3(0, 0, 0), count: 21)
        for k in 0..<5 {
            let q = finger(m, k); var c = m.base[k]; p[1 + k * 4] = rot.act(c)
            c += q.0.act(m.dir[k][0]) * m.seg[k][0]; p[2 + k * 4] = rot.act(c)
            c += q.1.act(m.dir[k][1]) * m.seg[k][1]; p[3 + k * 4] = rot.act(c)
            c += q.2.act(m.dir[k][2]) * m.seg[k][2]; p[4 + k * 4] = rot.act(c)
        }
        return p
    }
}

nonisolated struct HandContext { var fore: V3; var thumbNeutral: V3 }     // اتجاه الساعد، واتجاه الإبهام المحايد

nonisolated struct HandSolver {
    var model: HandModel, left: Bool
    var depth = false                                         // نستخدم العمق الحقيقي إذا كان موجود

    /// عقوبة الأوضاع اللي ما يقدر عليها الرسغ
    func wristPrior(_ q: Quat, _ c: HandContext) -> [Float] {
        let F = q.act(model.f), T = q.act(model.r)
        let bend = acos(clampf(dot(F, c.fore), -1, 1)), fl = Quat(from: F, to: c.fore).act(T)
        let tn = perp(c.thumbNeutral, c.fore), tw = len(tn) > 0.15 ? acos(clampf(dot(unit(perp(fl, c.fore)), unit(tn)), -1, 1)) : 0
        return [0.03 * bend, 0.55 * max(0, bend - rad(50)), 0.02 * tw, 0.45 * max(0, tw - rad(80))]
    }

    func residual(_ h: HandPose, _ obs: [V3], _ c: HandContext, _ prev: HandPose?) -> [Float] {
        var r = [Float](); r.reserveCapacity(100); let p = h.points(model)
        for i in 1..<21 { let w: Float = i == 5 || i == 9 || i == 13 || i == 17 ? 1.5 : 1; r.append((p[i].x - obs[i].x) * w); r.append((p[i].y - obs[i].y) * w); if depth { r.append((p[i].z - obs[i].z) * w * 0.8) } }
        for i in 0..<16 {
            r.append((h.a[i] - HandPose.relaxed[i]) * 0.035)
            r.append((max(0, HandPose.lo[i] - h.a[i]) + max(0, h.a[i] - HandPose.hi[i])) * 2)
        }
        for i in [4, 6, 7, 9, 10, 12] { r.append((h.a[i] - h.a[i + 3]) * 0.03) }        // الأصابع المتجاورة تتحرك سوا
        r += depth ? wristPrior(h.rot, c).map { $0 * 0.3 } : wristPrior(h.rot, c)
        if let q = prev { for i in 0..<16 { r.append((h.a[i] - q.a[i]) * 0.10) }; let d = h.rot * q.rot.inverse; let s: Float = d.w < 0 ? -2 : 2; r += [d.v.x * s * 0.25, d.v.y * s * 0.25, d.v.z * s * 0.25] }
        return r
    }

    /// Levenberg–Marquardt على 19 متغير
    func refine(_ start: HandPose, _ obs: [V3], _ c: HandContext, _ prev: HandPose?, _ iters: Int) -> (HandPose, Float) {
        var h = start, r = residual(h, obs, c, prev), e = r.reduce(0) { $0 + $1 * $1 }, lam: Float = 1e-3; let N = 19
        func step(_ h: HandPose, _ d: [Float]) -> HandPose { var o = h; o.rot = (Quat(rotvec: V3(d[0], d[1], d[2])) * h.rot).normalized; for i in 0..<16 { o.a[i] += d[i + 3] }; return o }
        for _ in 0..<iters {
            var d = [Float](repeating: 0, count: N); let M = r.count
            var J = [Float](repeating: 0, count: N * M), A = [Float](repeating: 0, count: N * (N + 1))
            for i in 0..<N { d[i] = 2e-3; let q = residual(step(h, d), obs, c, prev); d[i] = 0; for k in 0..<M { J[i * M + k] = (q[k] - r[k]) / 2e-3 } }
            J.withUnsafeBufferPointer { j in A.withUnsafeMutableBufferPointer { a in r.withUnsafeBufferPointer { e in normal(j.baseAddress!, e.baseAddress!, a.baseAddress!, N, M) } } }
            var ok = false
            for _ in 0..<4 {
                var B = A; for i in 0..<N { B[i * (N + 1) + i] += lam * (A[i * (N + 1) + i] + 1e-3) }
                let x = solve(B, N), t = step(h, x), q = residual(t, obs, c, prev), f = q.reduce(0) { $0 + $1 * $1 }
                if f < e { let gain = e - f; h = t; r = q; e = f; lam = max(1e-6, lam * 0.3); ok = gain > 1e-5; break } else { lam *= 5 }
            }
            if !ok { break }
        }
        return (h, e)
    }
    /// AᵀA و Aᵀb باستخدام SIMD (سريع حتى في وضع Debug)
    private func normal(_ J: UnsafePointer<Float>, _ r: UnsafePointer<Float>, _ A: UnsafeMutablePointer<Float>, _ n: Int, _ m: Int) {
        let w = m / 16, base = UnsafeRawPointer(J), rb = UnsafeRawPointer(r)
        func prod(_ a: UnsafeRawPointer, _ b: UnsafeRawPointer) -> Float {
            var s = SIMD16<Float>(repeating: 0); for k in 0..<w { s += a.loadUnaligned(fromByteOffset: k * 64, as: SIMD16<Float>.self) * b.loadUnaligned(fromByteOffset: k * 64, as: SIMD16<Float>.self) }
            var t = s.sum(); for k in (w * 16)..<m { t += a.loadUnaligned(fromByteOffset: k * 4, as: Float.self) * b.loadUnaligned(fromByteOffset: k * 4, as: Float.self) }; return t
        }
        for i in 0..<n { let a = base + i * m * 4; for j in i..<n { let s = prod(a, base + j * m * 4); A[i * (n + 1) + j] = s; A[j * (n + 1) + i] = s }; A[i * (n + 1) + n] = -prod(a, rb) }
    }
    private func solve(_ m: [Float], _ n: Int) -> [Float] {
        var a = m, x = [Float](repeating: 0, count: n); let w = n + 1
        a.withUnsafeMutableBufferPointer { a in
            for i in 0..<n { let p = abs(a[i * w + i]) > 1e-12 ? a[i * w + i] : 1e-12; for j in (i + 1)..<n where a[j * w + i] != 0 { let f = a[j * w + i] / p; for k in i...n { a[j * w + k] -= f * a[i * w + k] } } }
            for i in stride(from: n - 1, through: 0, by: -1) { var s = a[i * w + n]; if i + 1 < n { for k in (i + 1)..<n { s -= a[i * w + k] * x[k] } }; x[i] = s / (abs(a[i * w + i]) > 1e-12 ? a[i * w + i] : 1e-12) }
        }
        return x
    }

    /// بدون عمق كل صورة لها أكثر من تفسير ثلاثي الأبعاد: نحسبها كلها ثم نختار المسار المتصل عبر الزمن
    func solveRun(_ obs: [[V3]], _ ctx: [HandContext]) -> [HandPose] {
        // كل إطار مستقل، فنوزعهم على أنوية المعالج
        var C = [[(HandPose, Float)]](repeating: [], count: obs.count)
        C.withUnsafeMutableBufferPointer { buf in
            let slot = Slots(p: buf.baseAddress!)
            DispatchQueue.concurrentPerform(iterations: obs.count) { i in slot.p[i] = candidates(obs[i], ctx[i]) }
        }
        var cost = [C[0].map { $0.1 }], back = [[Int]]()
        for i in 1..<max(1, C.count) where i < C.count {
            var cs = [Float](), bs = [Int]()
            for a in C[i] {
                var b: Float = .infinity, bi = 0
                for (j, p) in C[i - 1].enumerated() { let w = (a.0.rot * p.0.rot.inverse).angle; var d: Float = 0; for k in 0..<16 { d += (a.0.a[k] - p.0.a[k]) * (a.0.a[k] - p.0.a[k]) }; let v = cost[i - 1][j] + 0.12 * w * w + 0.01 * d; if v < b { b = v; bi = j } }
                cs.append(b + a.1); bs.append(bi)
            }
            cost.append(cs); back.append(bs)
        }
        var j = cost.last!.indices.min { cost.last![$0] < cost.last![$1] }!, path = [HandPose](repeating: HandPose(), count: C.count)
        for i in stride(from: C.count - 1, through: 0, by: -1) { path[i] = C[i][j].0; if i > 0 { j = back[i - 1][j] } }
        for i in 1..<max(1, path.count) where i < path.count { path[i] = refine(path[i], obs[i], ctx[i], path[i - 1], 6).0 }
        return path
    }
    nonisolated private struct Slots: @unchecked Sendable { let p: UnsafeMutablePointer<[(HandPose, Float)]> }
    private func candidates(_ o: [V3], _ c: HandContext) -> [(HandPose, Float)] {
        var out = [(HandPose, Float)]()
        if depth {                                            // اتجاه الكف معروف من النقاط نفسها
            var h = HandPose(); h.rot = basis(o[9], o[5] - o[17]) * basis(model.dirMiddle, model.across).inverse
            return [refine(h, o, c, nil, 14)]
        }
        for t in stride(from: Float(-90), through: 90, by: 45) {
            for tilt in [Float(-35), 35] {
                let y = c.fore; var x = perp(c.thumbNeutral, y); if len(x) < 0.05 { x = perp(V3(0, 1, 0.3), y) }
                x = Quat(axis: y, angle: rad(t)).act(unit(x)); let q0 = basis(y, x) * basis(model.f, model.r).inverse
                var h = HandPose(); h.rot = Quat(axis: q0.act(model.flex[2]), angle: rad(tilt)) * q0
                out.append(refine(h, o, c, nil, 4))
            }
        }
        // نكمّل الحل لأفضل المرشحين فقط
        out.sort { $0.1 < $1.1 }; var best = [(HandPose, Float)]()
        for k in out where best.count < 4 && !best.contains(where: { ($0.0.rot * k.0.rot.inverse).angle < 0.25 }) { best.append(k) }
        return best.map { refine($0.0, o, c, nil, 10) }.sorted { $0.1 < $1.1 }
    }
    private func basis(_ y: V3, _ x: V3) -> Quat { let b = unit(y), a = unit(perp(x, b)); return Quat(x: a, y: b, z: cross(a, b)) }
}
