// SignRetargeter.swift — يحوّل نقاط SignPose إلى حركة على هيكل نورة أو فهد (نفس أسماء العظام)
import Foundation

nonisolated struct SignRetargeter {
    nonisolated struct Options {
        var preventHandOverlap = true
        var gap: Float = 0.001              // أقل مسافة بين اليدين بالمتر
        var maxPush: Float = 0.09           // أقصى إبعاد بين اليدين بالمتر
        var minRun = 4                      // نتجاهل ظهور اليد لأقل من 4 إطارات
        var bridge = 10                     // انقطاع قصير داخل نفس الظهور
        var armRun = 10                     // أقل مدة نعتبر فيها رفعة الذراع حقيقية بدون أصابع
        var hold = 30                       // إذا اختفت الأصابع أقل من هذا نتبع الرسغ من نقاط الجسم وما ننزل اليد
        var smoothing: Float = 1.1
        var body = SignBody.noura
    }
    let sk: SignSkeleton
    var opt = Options()

    private var ix = [String: Int](), W0 = [Quat](), P0 = [V3](), C = Quat.id    // الراحة في الإطار الموحد
    private var solver = [HandSolver]()                                          // [يسار، يمين]
    private var palm = [Float](), SW: Float = 0
    private static let F = ["Thumb", "Index", "Middle", "Ring", "Pinky"], S = ["Left", "Right"]
    // أطوال عظام الأصابع نسبةً لطول الكف (متوسط يد بالغ)
    private static let ratio: [[Float]] = [[0.47, 0.36, 0.30], [0.47, 0.27, 0.23], [0.52, 0.32, 0.25], [0.48, 0.30, 0.24], [0.37, 0.21, 0.21]]

    nonisolated enum Failure: Error { case missingJoint(String), emptyPose }

    init(skeleton s: SignSkeleton, options: Options = Options()) throws {
        sk = s; opt = options
        for (i, n) in s.names.enumerated() { ix[n] = i }
        var need = ["Hips", "Spine", "Chest", "Neck", "Head"]
        for d in Self.S { need += ["Shoulder", "UpperArm", "Forearm", "Hand"].map { d + $0 }; for f in Self.F { for i in 1...3 { need.append("\(d)\(f)\(i)") } } }
        for n in need where ix[n] == nil { throw Failure.missingJoint(n) }
        var R = [Quat](), P = [V3]()
        for i in s.names.indices { let p = s.parents[i]; R.append(p < 0 ? s.rotations[i] : (R[p] * s.rotations[i]).normalized); P.append(p < 0 ? s.translations[i] : P[p] + R[p].act(s.translations[i])) }
        // نستنتج جهة الشخصية من الهيكل نفسه، فما يهم محور الملف
        let up = unit(P[ix["Head"]!] - P[ix["Hips"]!]), lf = unit(perp(P[ix["LeftUpperArm"]!] - P[ix["RightUpperArm"]!], up)), fr = cross(lf, up)
        C = Quat(x: lf, y: up, z: fr).inverse
        W0 = R.map { (C * $0).normalized }; P0 = P.map { C.act($0) }
        let o = (P0[ix["LeftUpperArm"]!] + P0[ix["RightUpperArm"]!]) / 2; P0 = P0.map { $0 - o }
        SW = len(P0[ix["LeftUpperArm"]!] - P0[ix["RightUpperArm"]!])
        let rest = P0, idx = ix
        for (si, d) in Self.S.enumerated() {
            let p = { (n: String) in rest[idx[d + n]!] }; let w = p("Hand"); var m = HandModel()
            let pl = len(p("Middle1") - w); palm.append(pl)
            m.f = unit((p("Index1") + p("Middle1") + p("Ring1") + p("Pinky1")) / 4 - w); m.r = unit(perp(p("Index1") - p("Pinky1"), m.f)); m.n = cross(m.f, m.r) * (si == 0 ? 1 : -1)
            for (k, f) in Self.F.enumerated() {
                let a = p(f + "1"), b = p(f + "2"), c = p(f + "3"); m.base[k] = (a - w) / pl; m.dir[k] = [unit(b - a), unit(c - b), unit(c - b)]; m.seg[k] = Self.ratio[k]
                m.flex[k] = unit(cross(unit(c - a), m.n))
            }
            // الإبهام ينثني بميلان نحو الكف
            let a = unit(p("Thumb3") - p("Thumb1")), z = unit(perp(m.n, a)); let u0 = perp(m.f - m.r * 0.6, a), u = unit(perp(u0, z)); let t = rad(58)
            m.flex[0] = unit(cross(a, z * cos(t) + u * sin(t)))
            solver.append(HandSolver(model: m, left: si == 0))
        }
    }

    // MARK: سطح الجسم التقريبي (نسبةً لعرض الكتف) عشان اليد ما تدخل في الصدر أو الوجه
    private func surface(_ x: Float, _ y: Float) -> Float {
        let b = opt.body; var z: Float = -1
        if y < 0.074 { let u = x / b.width, q = 1 - u * u; if q > 0 { z = max(z, b.chest * q.squareRoot()) } }
        let u = x / b.headR.x, h = (y - b.headY) / b.headR.y, q = 1 - u * u - h * h; if q > 0 { z = max(z, b.headR.z * q.squareRoot()) }
        return z
    }

    /// وقفة مرتاحة قبل ما تبدأ أي إشارة
    func idle() throws -> SignClip {
        var p = [[Float]](repeating: [0.5, 0.3, 0], count: 17)
        p[11] = [0.6, 0.5, 0]; p[12] = [0.4, 0.5, 0]; p[13] = [0.62, 0.72, 0]; p[14] = [0.38, 0.72, 0]; p[15] = [0.62, 0.92, 0]; p[16] = [0.38, 0.92, 0]
        return try retarget(SignPose(fps: 25, text: nil, frames: [SignPose.Frame(pose: p, face: nil, lh: nil, rh: nil)]))
    }

    // MARK: التركيب
    func retarget(_ input: SignPose) throws -> SignClip {
        let src = input.squared()
        let N = src.frames.count; guard N > 0, src.frames.contains(where: { ($0.pose?.count ?? 0) >= 17 }) else { throw Failure.emptyPose }
        // الجسم: نكرر آخر إطار صالح إذا ضاع
        var B = [[V3]](), last = src.frames.first { ($0.pose?.count ?? 0) >= 17 }!.pose!
        for f in src.frames { if let p = f.pose, p.count >= 17 { last = p }; B.append(last.prefix(17).map { V3($0[0], -$0[1], 0) }) }
        for j in 0..<17 { let g = gaussian(B.map { $0[j] }, 1.0); for i in 0..<N { B[i][j] = g[i] } }
        // مقاس الكتف يتغير إذا المقطع مركّب من أكثر من مؤشر، فنقيسه محلياً
        let sws = gaussian(rollingMedian(B.map { len($0[11] - $0[12]) }, 30), 4), mid = B.map { ($0[11] + $0[12]) / 2 }
        // طول الذراع الحقيقي عند المؤشر: أطول ما ظهر في الصورة
        let armU = [(11, 13), (12, 14)].map { a in max(0.9, percentile(B.indices.map { len(B[$0][a.0] - B[$0][a.1]) / sws[$0] }, 0.9)) }
        let armF: [Float] = armU.map { $0 * 0.92 }

        // اليدين: تنظيف وتقطيع
        var raw = [src.frames.map { $0.lh }, src.frames.map { $0.rh }], runs = [[ClosedRange<Int>]]()
        // أحياناً يكتشف MediaPipe نفس اليد مرتين (يمين ويسار): نحذف النسخة الوهمية
        let total = [0, 1].map { s in raw[s].filter { $0 != nil }.count }
        for i in 0..<N {
            let sw = sws[i]
            if let l = raw[0][i], let r = raw[1][i], l.count == 21, r.count == 21 {
                let d = (0..<21).map { hypot(l[$0][0] - r[$0][0], l[$0][1] - r[$0][1]) }.reduce(0, +) / 21
                if d < 0.16 * sw { raw[total[0] < total[1] ? 0 : 1][i] = nil }
            }
            for s in 0..<2 { if let h = raw[s][i], h.count == 21 { let w = V3(h[0][0], -h[0][1], 0); if len(w - B[i][16 - s]) < 0.08 * sw && len(w - B[i][15 + s]) > 0.16 * sw { raw[s][i] = nil } } }
        }
        for s in 0..<2 {
            for i in 0..<N { if let h = raw[s][i], h.count < 21 || len(V3(h[0][0], -h[0][1], 0) - B[i][15 + s]) > 0.6 * sws[i] { raw[s][i] = nil } }
            var g = [ClosedRange<Int>](), a: Int? = nil
            for i in 0...N { let on = i < N && raw[s][i] != nil; if on && a == nil { a = i }; if !on, let b = a { g.append(b...(i - 1)); a = nil } }
            var m = [ClosedRange<Int>](); for r in g { if let l = m.last, r.lowerBound - l.upperBound <= opt.bridge { m[m.count - 1] = l.lowerBound...r.upperBound } else { m.append(r) } }
            // الظهور القصير المعزول وهمي، ثم نوصل بين الظهورات الحقيقية
            let real = m.filter { r in r.filter { raw[s][$0] != nil }.count >= opt.minRun }; var j = [ClosedRange<Int>]()
            for r in real { if let l = j.last, r.lowerBound - l.upperBound <= opt.hold { j[j.count - 1] = l.lowerBound...r.upperBound } else { j.append(r) } }
            for i in 0..<N where !real.contains(where: { $0.contains(i) }) { raw[s][i] = nil }
            runs.append(j)
        }
        var sizes = [Float](); for s in 0..<2 { for r in runs[s] { for i in r { if let h = raw[s][i] { sizes.append([5, 9, 17].map { hypot(h[$0][0] - h[0][0], h[$0][1] - h[0][1]) }.max()! / sws[i]) } } } }
        let handRatio = max(percentile(sizes, 0.88), 0.28)

        // هدف الرسغ والكوع لكل إطار
        let side: [Float] = [1, -1]; var wrist = [[V3]](), pole = [[V3]](), hand = [[HandPose]](), vis = [[Float]]()
        for s in 0..<2 {
            let sh = P0[ix[Self.S[s] + "UpperArm"]!], restW = V3(sh.x + side[s] * 0.13 * SW, sh.y - 1.52 * SW, 0.22 * SW), restE = V3(side[s] * 0.35, -1, -0.25)
            var on = [Float](repeating: 0, count: N); for r in runs[s] { for i in max(0, r.lowerBound - 3)...min(N - 1, r.upperBound + 3) { on[i] = 1 } }
            // ذراع مرفوعة بثبات بدون أصابع مكتشفة: نتبعها من نقاط الجسم
            var arm = [Bool](repeating: false, count: N), a0: Int? = nil
            for i in 0...N {
                let up = i < N && (B[i][15 + s].y - B[i][11 + s].y) / sws[i] > -0.95
                if up && a0 == nil { a0 = i }
                if !up, let a = a0 {
                    // إذا اليد برا الصورة يخمّن MediaPipe مكان الرسغ عشوائياً فيطلع الساعد منكمش: هذي مو حركة حقيقية
                    let fore = percentile((a..<i).map { len(B[$0][15 + s] - B[$0][13 + s]) / (sws[$0] * armF[s]) }, 0.5)
                    if i - a >= opt.armRun && fore >= 0.35 { for k in max(0, a - 4)..<min(N, i + 4) { arm[k] = true; on[k] = 1 } }
                    a0 = nil
                }
            }
            // عمق اليد يتبع طول الذراع مو عرض الكتف
            let P = { (n: String) in P0[ix[Self.S[s] + n]!] }, reach = min(SW, (len(P("Forearm") - P("UpperArm")) + len(P("Hand") - P("Forearm"))) / 1.6)
            var w = [V3](), e = [V3](), ctx = [HandContext](), mid1 = [V3]()
            for i in 0..<N {
                let sw = sws[i], S = B[i][11 + s], E = B[i][13 + s]; var W = B[i][15 + s]
                if let h = raw[s][i], on[i] > 0 { W = V3(h[0][0], -h[0][1], 0) }
                var u = (E - S) / (sw * armU[s]); let lu = min(len(u), 0.999); u.z = 0.75 * (1 - lu * lu).squareRoot(); if lu > 0.93 { u.z *= 0.6 }
                var f = (W - E) / (sw * armF[s]); let lf = min(len(f), 0.999); f.z = (1 - lf * lf).squareRoot()
                // يد نورة أصغر من يد المؤشر: نطابق وسط اليد مو الرسغ
                var c = V3(0, 0, 0); if let h = raw[s][i] { for q in h { c += V3(q[0] - h[0][0], -(q[1] - h[0][1]), 0) / 21 } }; mid1.append(c * max(0, 1 - (palm[s] / SW) / handRatio))
                let d = (W - mid[i]) / sw, up: Float = d.y > 0 ? opt.body.nose / (0.734 * SW) : 0.4 + 0.6 * reach / SW, z = u.z * armU[s] * 0.8 + f.z * armF[s] * 0.8
                let lift = opt.body.lift / SW * smooth((d.y + 1.0) / 0.6)     // مفصل كتف نورة أوطى من خط الكتف الظاهر
                w.append(V3(d.x, d.y * up + lift, max(0.45, min(1.15, z)) * reach / SW) * SW); e.append(unit(u)); ctx.append(HandContext(fore: unit(f), thumbNeutral: -unit(u)))
            }
            for i in 0..<N where raw[s][i] == nil && on[i] > 0 {
                let a = (0..<i).last { raw[s][$0] != nil }, b = ((i + 1)..<max(N, i + 1)).first { raw[s][$0] != nil }
                if let a = a, let b = b, b - a <= opt.hold { mid1[i] = mid1[a] + (mid1[b] - mid1[a]) * (Float(i - a) / Float(b - a)) } else if let k = a ?? b { mid1[i] = mid1[k] }
            }
            let ms = gaussian(mid1, 2); for i in 0..<N { w[i] += ms[i] / sws[i] * SW }
            // الأوضاع
            var hp = [HandPose?](repeating: nil, count: N)
            for r in runs[s] {
                let id = r.filter { raw[s][$0] != nil }
                let obs = id.map { i -> [V3] in let h = raw[s][i]!
                    let v = h.map { V3($0[0] - h[0][0], -($0[1] - h[0][1]), src.exact && $0.count > 2 ? -($0[2] - h[0][2]) : 0) }
                    let handScale = src.exact ? max(len(v[9]), 1e-4) : handRatio * sws[i]; return v.map { $0 / handScale } }
                var hs = solver[s]; hs.depth = src.exact
                let sol = hs.solveRun(obs, id.map { ctx[$0] }); for (k, i) in id.enumerated() { hp[i] = sol[k] }
                // القبضة: إذا كانت متجهة للكاميرا الأصابع تختفي ورا ظهر اليد وMediaPipe يقرأها نص مفتوحة،
                // فالحل ثنائي الأبعاد يطلع قبضة رخوة. انثناء الإصبع الحقيقي (3D) يبين القبضة بوضوح، فنكمّلها
                let curl = (0..<4).map { k in gaussian(id.map { Self.curl(raw[s][$0]!, 5 + k * 4) }, 1.5) }
                for (n, i) in id.enumerated() {
                    guard var h = hp[i] else { continue }
                    // قبضة كاملة من 0.45 وأقل، ولا تغيير من 0.62 وفوق عشان الأصابع المحنية (شكل C أو المخلب) تبقى مثل ما هي
                    var ts = (0..<4).map { smooth((0.62 - curl[$0][n]) / 0.17) }
                    // السبابة أقل نقطة دقيقة في القبضة: إذا باقي الأصابع مقبوضة وهي مو ممدودة فهي مقبوضة معها
                    ts[0] = max(ts[0], min(ts[1], ts[2], ts[3]) * smooth((0.78 - curl[0][n]) / 0.2))
                    for k in 0..<4 {
                        let t = ts[k], j = 4 + k * 3; guard t > 0 else { continue }
                        h.a[j] += max(0, 1.50 - h.a[j]) * t; h.a[j + 2] += max(0, 1.70 - h.a[j + 2]) * t; h.a[j + 1] *= 1 - t
                    }
                    hp[i] = h
                }
            }
            let seen = (0..<N).filter { hp[$0] != nil }
            for i in 0..<N where arm[i] && hp[i] == nil && !seen.contains(where: { abs($0 - i) <= opt.bridge }) {
                guard let a = seen.last(where: { $0 < i }), let b = seen.first(where: { $0 > i }), b - a <= opt.hold else { hp[i] = estimate(s, src.frames[i].pose, ctx[i]); continue }
            }
            // تعبئة الفراغات
            let known = (0..<N).filter { hp[$0] != nil }; var full = [HandPose](repeating: HandPose(), count: N)
            for i in 0..<N {
                let ny = ctx[i].fore, relaxed: HandPose = { var h = HandPose(); let y = unit(V3(side[s] * 0.12, -1, 0.15)), x = unit(perp(V3(-side[s] * 0.25, 0, 1), y)), m = solver[s].model
                    h.rot = Quat(x: x, y: y, z: cross(x, y)) * Quat(x: unit(perp(m.r, m.f)), y: m.f, z: cross(unit(perp(m.r, m.f)), m.f)).inverse; return h }(); _ = ny
                if let h = hp[i] { full[i] = h; continue }
                let a = known.last { $0 < i }, b = known.first { $0 > i }
                if let a = a, let b = b, b - a <= max(opt.bridge, opt.hold) { full[i] = mix(hp[a]!, hp[b]!, smooth(Float(i - a) / Float(b - a))) }
                else { let ta = a.map { smooth(Float(i - $0) / 9) } ?? 1, tb = b.map { smooth(Float($0 - i) / 9) } ?? 1; if ta < tb { full[i] = mix(hp[a!]!, relaxed, ta) } else if tb < 1 { full[i] = mix(hp[b!]!, relaxed, tb) } else { full[i] = relaxed } }
            }
            let q = soften(gaussian(full.map { $0.rot }, opt.smoothing)); for i in 0..<N { full[i].rot = q[i] }
            for k in 0..<16 { let g = gaussian(full.map { $0.a[k] }, opt.smoothing); for i in 0..<N { full[i].a[k] = clampf(g[i], HandPose.lo[k], HandPose.hi[k]) } }
            // يد ما اكتشفها النموذج = ذراع مرتاحة تحت، بدل ما تطير لمكان وهمي
            let k = gaussian(on, 2.6); w = w.indices.map { restW + (w[$0] - restW) * k[$0] }; e = e.indices.map { unit(unit(restE) * (1 - k[$0]) + e[$0] * k[$0]) }
            // تعديلات يدوية محفوظة داخل ملف الإشارة
            for i in 0..<N where i < src.nudges.count { w[i] += (s == 0 ? src.nudges[i].left : src.nudges[i].right) * SW }
            wrist.append(gaussian(w, opt.smoothing)); pole.append(gaussian(e, 1.5)); hand.append(full); vis.append(k)
        }

        // الجذع والرأس
        let slope = B.map { atan2($0[11].y - $0[12].y, $0[11].x - $0[12].x) }, s0 = rollingMedian(slope, 50), roll = gaussian(slope.indices.map { clampf((slope[$0] - s0[$0]) * 0.6, -0.12, 0.12) }, 2)
        let head = headPose(src).enumerated().map { $0.offset < src.nudges.count ? Quat(axis: V3(0, 0, 1), angle: src.nudges[$0.offset].head) * $0.element : $0.element }, sh = [P0[ix["LeftUpperArm"]!], P0[ix["RightUpperArm"]!]], ch = P0[ix["Chest"]!]
        var frames = [[Quat]](), apart = [V3](repeating: V3(0, 0, 0), count: N)
        for pass in 0..<(opt.preventHandOverlap ? 4 : 1) {
            frames = []; var pts = [[[V3]]](repeating: [], count: 2)
            // أولاً: مكان الكوع والرسغ لكل إطار
            struct Arm { var U = V3(0, 0, 0), fd = V3(0, 1, 0), W = V3(0, 0, 0), qu = Quat.id, bend: Float = 0 }
            var arms = [[Arm]](), upper = [[Float]](), fore = [[Float]]()
            for s in 0..<2 {
                let d = Self.S[s], u0 = P0[ix[d + "Forearm"]!] - sh[s], f0 = P0[ix[d + "Hand"]!] - P0[ix[d + "Forearm"]!], a = len(u0), b = len(f0), hq = frame(unit(u0), unit(f0), side[s])
                var A = [Arm](), e = [Float](), t = [Float]()
                for i in 0..<N {
                    let cq = Quat(axis: V3(0, 0, 1), angle: roll[i]), S0 = ch + cq.act(sh[s] - ch); var T = wrist[s][i]
                    var push: Float = 0; for q in hand[s][i].points(solver[s].model) { let p = T + q * palm[s]; push = max(push, surface(p.x, p.y) + 0.018 - p.z) }
                    T.z += push * min(1, vis[s][i] * 1.5)
                    let v = T - S0, l = clampf(len(v), abs(a - b) + 0.06 * SW, (a + b) * 0.995), n = unit(v), x = (a * a - b * b + l * l) / (2 * l), k = max(0, a * a - x * x).squareRoot()
                    var pl = perp(pole[s][i], n); if len(pl) < 0.05 { pl = perp(V3(side[s] * 0.5, -1, -0.3), n) }
                    let U = n * x + unit(pl) * k, fd = unit(n * l - U), qu = Quat(from: unit(u0), to: unit(U))
                    A.append(Arm(U: unit(U), fd: fd, W: S0 + n * l, qu: qu, bend: min(1, len(cross(unit(U), fd)) * 1.6)))
                    e.append((frame(unit(U), fd, side[s]) * hq.inverse * qu.inverse).twist(about: unit(U)))
                }
                // ثم لفة الذراع كسلسلة متصلة عبر الزمن، عشان ما تنقلب فجأة عند 180 درجة
                let eu = settle(e); let us = gaussian(eu.indices.map { eu[$0] * 0.6 * A[$0].bend }, 1.5)
                for i in 0..<N { let uq = Quat(axis: A[i].U, angle: us[i]) * A[i].qu, fq = Quat(from: uq.act(unit(f0)), to: A[i].fd) * uq; t.append((hand[s][i].rot * fq.inverse).twist(about: A[i].fd)) }
                arms.append(A); upper.append(us); fore.append(gaussian(settle(t), 1.5))
            }
            for i in 0..<N {
                let cq = Quat(axis: V3(0, 0, 1), angle: roll[i]); var G = [String: Quat](); G["Chest"] = cq
                G["Head"] = cq * head[i]; G["Neck"] = cq * Quat.slerp(.id, head[i], 0.4)
                for s in 0..<2 {
                    let d = Self.S[s], h = hand[s][i], m = arms[s][i], f0 = P0[ix[d + "Hand"]!] - P0[ix[d + "Forearm"]!], fd = m.fd, Wp = m.W
                    let uq = (Quat(axis: m.U, angle: upper[s][i]) * m.qu).normalized
                    let fq = (Quat(axis: fd, angle: fore[s][i] * 0.55) * (Quat(from: uq.act(unit(f0)), to: fd) * uq)).normalized
                    G[d + "Shoulder"] = cq; G[d + "UpperArm"] = uq; G[d + "Forearm"] = fq; G[d + "Hand"] = h.rot
                    for (k, f) in Self.F.enumerated() { let q = h.finger(solver[s].model, k); G[d + f + "1"] = h.rot * q.0; G[d + f + "2"] = h.rot * q.1; G[d + f + "3"] = h.rot * q.2 }
                    pts[s].append(spheres(s, Wp, fd, G))
                }
                frames.append(local(G))
            }
            if !opt.preventHandOverlap || pass == 3 { break }
            guard let d = separate(pts[0], pts[1]) else { break }
            // المجموع محدود: اليدين المتلاصقة تبقى متلاصقة وما تبعد عن مكان الإشارة
            for i in 0..<N {
                var t = apart[i] + d[i]; let l = len(t); if l > opt.maxPush { t = t * (opt.maxPush / l) }
                let e = t - apart[i]; apart[i] = t; wrist[0][i] -= e * 0.5; wrist[1][i] += e * 0.5
            }
        }
        return SignClip(fps: src.fps, names: sk.names, rotations: frames, face: faceWeights(src))
    }

    // MARK: أدوات
    /// إذا لفّت الكف أسرع من الممكن بين إطارين، نوزّع اللفة على الإطارات اللي حولها
    private func soften(_ x: [Quat]) -> [Quat] {
        var q = x; let n = q.count
        for _ in 0..<10 {
            guard let i = (1..<max(1, n)).filter({ (q[$0] * q[$0 - 1].inverse).angle > rad(38) }).max(by: { (q[$0] * q[$0 - 1].inverse).angle < (q[$1] * q[$1 - 1].inverse).angle }) else { break }
            let a = max(0, i - 5), b = min(n - 1, i + 4), p = q
            for k in a...b { q[k] = Quat.slerp(p[a], p[b], smooth(Float(k - a) / Float(b - a))) }
        }
        return q
    }
    /// يختار لكل زاوية الدورة الأنسب (−360، 0، +360) بحيث تبقى السلسلة متصلة وقريبة من الصفر
    private func settle(_ x: [Float]) -> [Float] {
        let K: [Float] = [-2 * .pi, 0, 2 * .pi]; var cost = [[Float]](), back = [[Int]]()
        for i in x.indices {
            var c = [Float](), b = [Int]()
            for k in 0..<3 {
                let v = x[i] + K[k], own = 0.03 * v * v; if i == 0 { c.append(own); b.append(0); continue }
                var m = Float.infinity, mj = 0; for j in 0..<3 { let d = v - x[i - 1] - K[j], q = cost[i - 1][j] + d * d; if q < m { m = q; mj = j } }
                c.append(m + own); b.append(mj)
            }
            cost.append(c); back.append(b)
        }
        guard var k = cost.last?.indices.min(by: { cost.last![$0] < cost.last![$1] }) else { return x }
        var o = x; for i in stride(from: x.count - 1, through: 0, by: -1) { o[i] = x[i] + K[k]; k = back[i][k] }
        return o
    }
    /// يد مفتوحة مرتاحة باتجاه نقاط الكف الثلاث في هيكل الجسم (خنصر 17، سبابة 19، إبهام 21)
    private func estimate(_ s: Int, _ p: [[Float]]?, _ c: HandContext) -> HandPose {
        var h = HandPose(), f = c.fore, t = c.thumbNeutral; let m = solver[s].model; h.a = HandPose.relaxed.map { $0 * 0.6 }
        if let p = p, p.count > 22 {
            let v = { (i: Int) in V3(p[i + s][0] - p[15 + s][0], -(p[i + s][1] - p[15 + s][1]), 0) }, d = (v(17) + v(19)) / 2
            if len(d) > 1e-4 { f = unit(c.fore + V3(unit(d).x, unit(d).y, 0) * 0.6) }
        }
        t = perp(t, f); if len(t) < 0.05 { t = perp(V3(0, 1, 0.3), f) }; let x = unit(t), mr = unit(perp(m.r, m.f))
        h.rot = Quat(x: x, y: f, z: cross(x, f)) * Quat(x: mr, y: m.f, z: cross(mr, m.f)).inverse; return h
    }
    /// مسافة طرف الإصبع عن مفصله الأول ÷ طول الإصبع كامل: 1 ممدود، وحوالي 0.4 أو أقل مقبوض. ما يتأثر بزاوية الكاميرا إذا فيه عمق
    private static func curl(_ h: [[Float]], _ b: Int) -> Float {
        let p = { (i: Int) in V3(h[i][0], h[i][1], h[i].count > 2 ? h[i][2] : 0) }
        let full = len(p(b + 1) - p(b)) + len(p(b + 2) - p(b + 1)) + len(p(b + 3) - p(b + 2))
        return full > 1e-6 ? len(p(b + 3) - p(b)) / full : 1
    }
    private func smooth(_ t: Float) -> Float { let x = clampf(t, 0, 1); return x * x * (3 - 2 * x) }
    private func mix(_ a: HandPose, _ b: HandPose, _ t: Float) -> HandPose { var o = a; o.rot = Quat.slerp(a.rot, b.rot, t); for i in 0..<16 { o.a[i] = a.a[i] + (b.a[i] - a.a[i]) * t }; return o }
    private func frame(_ u: V3, _ f: V3, _ s: Float) -> Quat { var x = cross(u, f); if len(x) < 0.02 { x = V3(-1, 0, 0) }; let a = unit(perp(x, u)); return Quat(x: a, y: u, z: cross(a, u)) }
    /// دوران عالمي عن الراحة -> دوران محلي كامل
    private func local(_ G: [String: Quat]) -> [Quat] {
        var D = [Quat](repeating: .id, count: sk.names.count), o = D
        for i in sk.names.indices {
            let p = sk.parents[i]; D[i] = G[sk.names[i]] ?? (p < 0 ? .id : D[p]); let w = D[i] * W0[i]
            o[i] = (p < 0 ? C.inverse * w : (D[p] * W0[p]).inverse * w).normalized
        }
        return o
    }

    private static let R: [Float] = { var r: [Float] = []; for k in [[0.0135, 0.0108, 0.0100, 0.0084], [0.0100, 0.0088, 0.0079, 0.0070], [0.0102, 0.0090, 0.0080, 0.0071], [0.0098, 0.0085, 0.0076, 0.0067], [0.0087, 0.0074, 0.0066, 0.0059]] as [[Float]] { for i in 0..<3 { for t in 0..<4 { r.append(k[i] + (k[i + 1] - k[i]) * Float(t) / 3) } } }
        for k in 0..<5 { for _ in 1...4 { r.append(k == 0 ? 0.0155 : 0.0135) } }; return r + [0.026, 0.027, 0.028, 0.029, 0.030] }()
    /// كرات تغطي الأصابع والكف وطرف الكم بمقاس يد الشخصية نفسها
    private func spheres(_ s: Int, _ w: V3, _ fd: V3, _ G: [String: Quat]) -> [V3] {
        let d = Self.S[s], w0 = P0[ix[d + "Hand"]!], hq = G[d + "Hand"]!; var o = [V3](), bases = [V3]()
        for f in Self.F {
            let j = (1...3).map { P0[ix["\(d)\(f)\($0)"]!] }; var c = w + hq.act(j[0] - w0); bases.append(c); let bone = [j[1] - j[0], j[2] - j[1], (j[2] - j[1]) * 0.92]
            for i in 0..<3 { let v = G["\(d)\(f)\(i + 1)"]!.act(bone[i]); for t in 0..<4 { o.append(c + v * (Float(t) / 3)) }; c += v }
        }
        for b in bases { for t in 1...4 { o.append(w + (b - w) * (Float(t) / 4.4)) } }
        for t in 0..<5 { o.append(w - fd * (0.02 * Float(t))) }
        return o
    }
    /// إزاحة ناعمة بين اليدين تكفي لفك أي تداخل، أو nil إذا ما فيه تداخل
    private func separate(_ L: [[V3]], _ R: [[V3]]) -> [V3]? {
        let r = Self.R, n = L.count, m = r.count, far = m - 5
        func need(_ i: Int, _ o: V3, _ u: V3) -> Float {            // أقصر مسافة على الاتجاه u تفك التداخل
            var iv = [(Float, Float)]()
            for a in 0..<m { for b in 0..<m where !(a >= far && b >= far) { let p = R[i][b] + o - L[i][a], q = r[a] + r[b] + opt.gap, h = dot(p, u), k = h * h - dot(p, p) + q * q; if k > 0 { let s = k.squareRoot(); if -h + s > 0 { iv.append((-h - s, -h + s)) } } } }
            iv.sort { $0.0 < $1.0 }; var t: Float = 0; for v in iv { if v.0 >= t { break }; t = max(t, v.1) }; return t
        }
        func hit(_ i: Int, _ o: V3) -> Bool { let g = R[i][far] + o - L[i][far]; if dot(g, g) > 0.25 { return false }; for a in 0..<m { for b in 0..<m where !(a >= far && b >= far) { let q = r[a] + r[b] + opt.gap * 0.5; let p = R[i][b] + o - L[i][a]; if dot(p, p) < q * q { return true } } }; return false }
        let zero = V3(0, 0, 0), bad = (0..<n).filter { hit($0, zero) }; if bad.isEmpty { return nil }
        var U = [V3](); for x in [-1, 0, 1] as [Float] { for y in [-1, 0, 1] as [Float] { for z in [-1, 0, 1] as [Float] where x != 0 || y != 0 || z != 0 { U.append(unit(V3(x, y, z))) } } }
        let set = Set(bad); var O = [[V3]](), cost = [[Float]](), back = [[Int]]()
        for i in 0..<n {
            let t = set.contains(i) ? U.map { need(i, zero, $0) } : [Float](repeating: 0, count: U.count); O.append(U.indices.map { U[$0] * t[$0] })
            if i == 0 { cost.append(t); back.append([]); continue }
            var c = [Float](), bk = [Int]()
            if !set.contains(i) && !set.contains(i - 1) { let j = cost[i - 1].indices.min { cost[i - 1][$0] < cost[i - 1][$1] }!; c = [Float](repeating: cost[i - 1][j], count: U.count); bk = [Int](repeating: j, count: U.count) }
            else { for k in U.indices { var b: Float = .infinity, bi = 0; for j in U.indices { let v = cost[i - 1][j] + 3 * len(O[i][k] - O[i - 1][j]); if v < b { b = v; bi = j } }; c.append(b + t[k]); bk.append(bi) } }
            cost.append(c); back.append(bk)
        }
        var j = cost[n - 1].indices.min { cost[n - 1][$0] < cost[n - 1][$1] }!, d = [V3](repeating: zero, count: n)
        for i in stride(from: n - 1, through: 0, by: -1) { d[i] = O[i][j]; if i > 0 { j = back[i][j] } }
        d = gaussian(d, 2.5)
        for _ in 0..<20 {
            var add = [V3](repeating: zero, count: n), any = false
            for i in 0..<n where hit(i, d[i]) { any = true; let c = (len(d[i]) > 1e-4 ? [unit(d[i])] : []) + U; var b: Float = .infinity; for (k, u) in c.enumerated() { let t = need(i, d[i], u) * (k == 0 ? 1 : 2); if t < b { b = t; add[i] = u * (k == 0 ? t : t / 2) } } }
            if !any { break }; let g = gaussian(add, 1.5); for i in 0..<n { d[i] += g[i] * 1.6 }
        }
        return d
    }

    // MARK: الوجه
    private func fp(_ f: [[Float]], _ i: Int) -> V3 { V3(f[i][0], -f[i][1], 0) }
    private func headPose(_ s: SignPose) -> [Quat] {
        var yaw = [Float](), pitch = [Float](), roll = [Float](), l: (Float, Float, Float) = (0, 0, 0)
        for f in s.frames {
            if let p = f.face, p.count >= 468 {
                let a = fp(p, 234), b = fp(p, 454), t = fp(p, 10), c = fp(p, 152), n = fp(p, 1), h = len(t - c), w = len(b - a)
                let x = unit(b - a), y = unit(perp(t - c, x)); l = (asin(clampf(dot(n - (a + b) / 2, x) / (w * 0.62), -0.8, 0.8)), dot(n - (t + c) / 2, y) / h, atan2(x.y, x.x))
            }
            yaw.append(l.0); pitch.append(l.1); roll.append(l.2)
        }
        let c = [yaw, pitch, roll].map { rollingMedian($0, 50) }
        let a = gaussian(yaw.indices.map { clampf(yaw[$0] - c[0][$0], -0.6, 0.6) }, 1.6), b = gaussian(pitch.indices.map { clampf((pitch[$0] - c[1][$0]) * 2.2, -0.35, 0.35) }, 1.6), r = gaussian(roll.indices.map { clampf(roll[$0] - c[2][$0], -0.35, 0.35) }, 1.6)
        return a.indices.map { (Quat(axis: V3(0, 0, 1), angle: r[$0]) * Quat(axis: V3(0, 1, 0), angle: a[$0]) * Quat(axis: V3(1, 0, 0), angle: -b[$0])).normalized }
    }
    /// أوزان بأسماء ARKit الموجودة في نورة
    private func faceWeights(_ s: SignPose) -> [String: [Float]] {
        var g: [[Float]] = [], l: [Float] = [0, 0.4, 0.3, 0.3, 0, 0.2, 0.2]
        for f in s.frames {
            if let p = f.face, p.count >= 468 {
                let d = { (a: Int, b: Int) in len(self.fp(p, a) - self.fp(p, b)) }, h = d(10, 152), w = d(234, 454)
                let lip = (fp(p, 61).y + fp(p, 291).y) / 2 - (fp(p, 13).y + fp(p, 14).y) / 2
                l = [d(13, 14) / h, d(61, 291) / w, d(386, 374) / d(362, 263), d(159, 145) / d(33, 133), lip / h, d(334, 386) / h, d(105, 159) / h]
            }
            g.append(l)
        }
        func ch(_ i: Int) -> [Float] { g.map { $0[i] } }
        func ramp(_ x: [Float], _ a: Float, _ b: Float, _ s: Float = 0.8) -> [Float] { gaussian(x.map { clampf(($0 - a) / (b - a), 0, 1) }, s) }
        let W = percentile(ch(1), 0.5), S = percentile(ch(4), 0.5), eL = percentile(ch(2), 0.6), eR = percentile(ch(3), 0.6), bL = percentile(ch(5), 0.4), bR = percentile(ch(6), 0.4)
        let lip = ch(4), base = rollingMedian(lip, 50), smile = gaussian(lip.indices.map { clampf((lip[$0] - max(S, base[$0]) - 0.006) / 0.03, 0, 1) * 0.5 }, 1.5), brow = zip(ramp(ch(5), bL * 1.08, bL * 1.45, 1.5), ramp(ch(6), bR * 1.08, bR * 1.45, 1.5)).map { ($0 + $1) / 2 }
        return ["jawOpen": ramp(ch(0), 0.012, 0.20).map { $0 * 0.85 }, "mouthPucker": ramp(ch(1), W * 0.93, W * 0.70), "mouthSmileLeft": smile, "mouthSmileRight": smile,
                "eyeBlinkLeft": ramp(ch(2), eL * 0.72, eL * 0.32, 0.5), "eyeBlinkRight": ramp(ch(3), eR * 0.72, eR * 0.32, 0.5), "browInnerUp": brow, "browOuterUpLeft": brow, "browOuterUpRight": brow]
    }
}
