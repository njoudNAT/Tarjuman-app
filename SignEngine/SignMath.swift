// SignMath.swift — رياضيات خفيفة بدون أي مكتبة، تشتغل على iOS وmacOS
import Foundation

typealias V3 = SIMD3<Float>

@inline(__always) nonisolated func dot(_ a: V3, _ b: V3) -> Float { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) nonisolated func cross(_ a: V3, _ b: V3) -> V3 { V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
@inline(__always) nonisolated func len(_ a: V3) -> Float { dot(a, a).squareRoot() }
@inline(__always) nonisolated func unit(_ a: V3) -> V3 { let l = len(a); return l > 1e-8 ? a / l : V3(0, 1, 0) }
/// مركّبة a العمودية على n (وحدة)
@inline(__always) nonisolated func perp(_ a: V3, _ n: V3) -> V3 { a - n * dot(a, n) }
@inline(__always) nonisolated func clampf(_ x: Float, _ a: Float, _ b: Float) -> Float { min(b, max(a, x)) }
@inline(__always) nonisolated func rad(_ d: Float) -> Float { d * .pi / 180 }

nonisolated struct Quat {
    var v: V3, w: Float
    static let id = Quat(v: V3(0, 0, 0), w: 1)
    init(v: V3, w: Float) { self.v = v; self.w = w }
    init(axis: V3, angle: Float) { v = unit(axis) * sin(angle / 2); w = cos(angle / 2) }
    /// متجه دوران (المحور × الزاوية)
    init(rotvec r: V3) { let a = len(r); if a < 1e-7 { v = r * 0.5; w = 1 } else { v = r / a * sin(a / 2); w = cos(a / 2) } }
    /// أقصر دوران من a إلى b
    init(from a: V3, to b: V3) {
        let u = unit(a), t = unit(b), d = dot(u, t)
        if d < -0.99999 { let o = abs(u.x) < 0.8 ? V3(1, 0, 0) : V3(0, 1, 0); self.init(axis: cross(u, o), angle: .pi) }
        else { let q = Quat(v: cross(u, t), w: 1 + d); self = q.normalized }
    }
    /// من أعمدة مصفوفة دوران
    init(x: V3, y: V3, z: V3) {
        let t = x.x + y.y + z.z; var q: Quat
        if t > 0 { let s = (t + 1).squareRoot() * 2; q = Quat(v: V3(y.z - z.y, z.x - x.z, x.y - y.x) / s, w: s / 4) }
        else if x.x > y.y && x.x > z.z { let s = (1 + x.x - y.y - z.z).squareRoot() * 2; q = Quat(v: V3(s / 4, (y.x + x.y) / s, (z.x + x.z) / s), w: (y.z - z.y) / s) }
        else if y.y > z.z { let s = (1 + y.y - x.x - z.z).squareRoot() * 2; q = Quat(v: V3((y.x + x.y) / s, s / 4, (z.y + y.z) / s), w: (z.x - x.z) / s) }
        else { let s = (1 + z.z - x.x - y.y).squareRoot() * 2; q = Quat(v: V3((z.x + x.z) / s, (z.y + y.z) / s, s / 4), w: (x.y - y.x) / s) }
        self = q.normalized
    }
    var normalized: Quat { let l = (dot(v, v) + w * w).squareRoot(); return Quat(v: v / l, w: w / l) }
    var inverse: Quat { Quat(v: -v, w: w) }
    var angle: Float { 2 * atan2(len(v), abs(w)) }
    static func * (a: Quat, b: Quat) -> Quat { Quat(v: a.v * b.w + b.v * a.w + cross(a.v, b.v), w: a.w * b.w - dot(a.v, b.v)) }
    @inline(__always) func act(_ p: V3) -> V3 { let t = cross(v, p) * 2; return p + t * w + cross(v, t) }
    static func slerp(_ a: Quat, _ b0: Quat, _ t: Float) -> Quat {
        var b = b0, d = dot(a.v, b.v) + a.w * b.w
        if d < 0 { b = Quat(v: -b.v, w: -b.w); d = -d }
        if d > 0.9995 { return Quat(v: a.v + (b.v - a.v) * t, w: a.w + (b.w - a.w) * t).normalized }
        let o = acos(d), s = sin(o), x = sin((1 - t) * o) / s, y = sin(t * o) / s
        return Quat(v: a.v * x + b.v * y, w: a.w * x + b.w * y)
    }
    /// زاوية اللف حول محور
    func twist(about n: V3) -> Float { var a = 2 * atan2(dot(v, n), w); if a > .pi { a -= 2 * .pi }; if a < -.pi { a += 2 * .pi }; return a }
}

nonisolated func gaussian(_ x: [Float], _ s: Float) -> [Float] {
    if x.count < 2 || s <= 0 { return x }
    let r = Int((3 * s).rounded(.up)); let k = (-r...r).map { exp(-0.5 * Float($0 * $0) / (s * s)) }; let t = k.reduce(0, +)
    return x.indices.map { i in var a: Float = 0; for j in -r...r { a += k[j + r] * x[min(x.count - 1, max(0, i + j))] }; return a / t }
}
nonisolated func gaussian(_ x: [V3], _ s: Float) -> [V3] {
    let a = gaussian(x.map { $0.x }, s), b = gaussian(x.map { $0.y }, s), c = gaussian(x.map { $0.z }, s)
    return x.indices.map { V3(a[$0], b[$0], c[$0]) }
}
nonisolated func gaussian(_ x: [Quat], _ s: Float) -> [Quat] {
    if x.count < 2 { return x }
    let r = Int((3 * s).rounded(.up))
    return x.indices.map { i in
        let c = x[i]; var v = V3(0, 0, 0), w: Float = 0
        for j in -r...r { let q = x[min(x.count - 1, max(0, i + j))]; let g = exp(-0.5 * Float(j * j) / (s * s)) * (dot(c.v, q.v) + c.w * q.w < 0 ? -1 : 1); v += q.v * g; w += q.w * g }
        return Quat(v: v, w: w).normalized
    }
}
nonisolated func percentile(_ x: [Float], _ p: Float) -> Float { if x.isEmpty { return 0 }; let s = x.sorted(); return s[min(s.count - 1, Int(Float(s.count - 1) * p))] }
nonisolated func rollingMedian(_ x: [Float], _ r: Int) -> [Float] {
    x.indices.map { percentile(Array(x[max(0, $0 - r)...min(x.count - 1, $0 + r)]), 0.5) }
}
