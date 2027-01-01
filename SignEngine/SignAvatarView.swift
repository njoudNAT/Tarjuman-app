// SignAvatarView.swift — يعرض نورة وفهد في SwiftUI ويشغّل عليهم ناتج الموديل
// الربط مع PlayerViewModel: loadSequence / play / pause / restart / seek / setSpeed مثل AvatarController
// يحتاج iOS 18 أو macOS 15 (تعابير الوجه في RealityKit)
import Foundation
import SwiftUI
import RealityKit
import Combine

@MainActor
final class SignAvatarPlayer: ObservableObject {
    @Published private(set) var isReady = false
    @Published private(set) var isPlaying = false
    @Published private(set) var isPreparing = false
    @Published private(set) var message: String?

    // نفس أحداث AvatarController
    var onStep: ((Int) -> Void)?
    var onProgress: ((Double) -> Void)?
    var onEnded: (() -> Void)?
    var onStarted: (() -> Void)?
    private let avatar: String, options: SignRetargeter.Options
    private static var signs: [String: SignClip] = [:]      // الإشارة تنحسب مرة وحدة فقط
    private var ids: [String] = [], movie: SignClip?, idle: SignClip?, starts: [Int] = [], step = -1, speed = 1.0, wantsPlay = false, sinceReport = 0.0
    private var stopAt: Int?, wantsRange: (Int, Int)?        // إعادة كلمة وحدة

    let root = Entity()
    /// "Noura" أو "Fahd": اسم ملف USDZ داخل التطبيق
    init(avatar: String = "Noura") {
        self.avatar = avatar; var o = SignRetargeter.Options(); o.body = avatar == "Fahd" ? .fahd : .noura; options = o
    }
    private func key(_ id: String) -> String { avatar + "/" + id }
    private struct Part { let model: ModelEntity; let joints: [Int]; let face: [[(slot: Int, name: String)]] }
    private var parts: [Part] = [], skeleton: SignSkeleton?, clip: SignClip?, time = 0.0, cache: [Data: SignClip] = [:]
    private let camera = PerspectiveCamera()

    func load() async {
        guard skeleton == nil else { return }
        do {
            let e = try await Entity(named: avatar, in: .main)
            var models: [ModelEntity] = []; collect(e, &models)
            showInnerSide(of: models)
            guard let main = models.first(where: { !$0.jointNames.isEmpty }) else { message = "ملف \(avatar) ما فيه هيكل عظمي"; return }
            // أسماء العظام في RealityKit مسارات كاملة مثل Hips/Spine/Chest
            let paths = main.jointNames, rest = main.jointTransforms
            let sk = SignSkeleton(names: paths.map(Self.leaf), parents: paths.map { p in paths.firstIndex(of: Self.parent(p)) ?? -1 },
                                  translations: rest.map { $0.translation }, rotations: rest.map { Quat(v: $0.rotation.imag, w: $0.rotation.real) })
            parts = models.map { m in
                Part(model: m, joints: m.jointNames.map { n in sk.names.firstIndex(of: Self.leaf(n)) ?? -1 },
                     face: m.blendWeightNames.map { set in set.enumerated().map { (slot: $0.offset, name: Self.leaf($0.element)) } })
            }
            skeleton = sk; root.addChild(e)
            idle = try SignRetargeter(skeleton: sk, options: options).idle(); clip = idle; apply(0, 0, 0); isReady = true
            if !ids.isEmpty { await prepare() }
        } catch { message = "تعذر تحميل \(avatar): \(error.localizedDescription)" }
    }

    /// شغّل ناتج الموديل مباشرة (Data بنفس شكل result.json)
    func play(json data: Data) async {
        guard let sk = skeleton, !isPreparing else { return }
        message = nil
        if let c = cache[data] { start(c); return }
        isPreparing = true; defer { isPreparing = false }
        do {
            let opt = options
            // الحساب برا الخيط الرئيسي عشان الشاشة ما تعلّق
            let c = try await Task.detached(priority: .userInitiated) { () throws -> SignClip in
                let pose = try JSONDecoder().decode(SignPose.self, from: data)
                return try SignRetargeter(skeleton: sk, options: opt).retarget(pose)
            }.value
            if cache.count > 20 { cache.removeAll() }
            cache[data] = c; start(c)
        } catch { message = "تعذر تشغيل الإشارة: \(error)" }
    }
    /// شغّل ملف JSON موجود داخل التطبيق
    func play(file name: String) async {
        guard let u = Bundle.main.url(forResource: name, withExtension: "json"), let d = try? Data(contentsOf: u) else {
            message = "ما لقيت \(name).json داخل التطبيق، تأكد من Target Membership"; return
        }
        await play(json: d)
    }
    private func start(_ c: SignClip) { clip = c; movie = c; starts = [0]; begin(at: 0) }

    // MARK: جملة كاملة من SignTranslator
    func loadSequence(_ list: [String]) {
        guard list != ids else { return }
        ids = list; movie = nil
        if isReady { Task { await prepare() } }
    }
    private func prepare() async {
        guard let sk = skeleton, !ids.isEmpty, !isPreparing else { return }
        let list = ids, need = Array(Set(list)).filter { Self.signs[key($0)] == nil }, opt = options
        isPreparing = true; message = nil
        do {
            let made = try await Task.detached(priority: .userInitiated) { () throws -> [String: SignClip] in
                var o: [String: SignClip] = [:]; for id in need { o[id] = try SignFile.clip(id, sk, opt) }; return o
            }.value
            for (id, c) in made { Self.signs[key(id)] = c }
        } catch { isPreparing = false; wantsPlay = false; message = "تعذر تجهيز الإشارة: \(error.localizedDescription)"; return }
        isPreparing = false
        if list != ids { await prepare(); return }              // تغيّرت الجملة أثناء التجهيز
        assemble(list)
    }
    /// نبدأ وننتهي بوقفة الراحة عشان ما تقفز اليد
    private func assemble(_ list: [String]) {
        var parts: [SignClip] = []
        if let r = idle { parts.append(r) }
        for id in list { if let c = Self.signs[key(id)] { parts.append(c) } }
        if let r = idle { parts.append(r) }
        let joined = SignFile.join(parts)
        movie = joined.0; starts = joined.1
        if idle != nil { starts = Array(starts.dropFirst().dropLast()) }
        if !starts.isEmpty { starts[0] = 0 }
        if let r = wantsRange { wantsRange = nil; wantsPlay = false; playSteps(r.0, r.1) }
        else if wantsPlay { wantsPlay = false; begin(at: 0) }
    }
    private func begin(at t: Double, until end: Int? = nil) {
        guard let m = movie, !m.rotations.isEmpty else { return }
        stopAt = end
        clip = m; time = t; step = -1; isPlaying = true; onStarted?()
    }
    func play() {
        guard let m = movie else { wantsPlay = !ids.isEmpty; return }
        begin(at: time * m.fps >= Double(m.rotations.count - 1) ? 0 : time)
    }
    /// يعيد الإشارات من from إلى to فقط ثم يوقف
    func playSteps(_ from: Int, _ to: Int) {
        guard let m = movie else { wantsRange = (from, to); return }
        guard starts.indices.contains(from), starts.indices.contains(to), from <= to else { return }
        let end = to + 1 < starts.count ? starts[to + 1] - 8 : m.rotations.count - 1      // قبل الانتقال للإشارة اللي بعدها
        begin(at: Double(starts[from]) / m.fps, until: max(starts[from], end))
    }
    func pause() { isPlaying = false; wantsPlay = false; wantsRange = nil }
    func restart() { if movie == nil { wantsPlay = !ids.isEmpty } else { begin(at: 0) } }
    func setSpeed(_ s: Double) { speed = s }
    func seek(_ f: Double) {
        guard let m = movie, !m.rotations.isEmpty else { return }
        stopAt = nil; clip = m; let x = max(0, min(1, f)) * Double(m.rotations.count - 1); time = x / m.fps
        apply(Int(x), min(Int(x) + 1, m.rotations.count - 1), Float(x - Double(Int(x)))); report(Int(x))
    }
    private func report(_ frame: Int) {
        let s = max(0, (starts.lastIndex { $0 <= frame }) ?? 0); if s != step { step = s; onStep?(s) }
    }

    /// تُستدعى مع كل إطار عرض
    func tick(_ dt: Double) {
        guard isPlaying, let c = clip, !c.rotations.isEmpty else { return }
        time += min(dt, 0.1) * speed; let last = min(stopAt ?? Int.max, c.rotations.count - 1), all = c.rotations.count - 1, x = min(time * c.fps, Double(last)), i = Int(x)
        apply(i, min(i + 1, last), Float(x - Double(i))); report(i); sinceReport += dt
        if x >= Double(last) {
            isPlaying = false; let single = stopAt != nil; stopAt = nil
            if !single { onProgress?(1) }
            onEnded?()
        }
        else if sinceReport > 0.1 { sinceReport = 0; onProgress?(x / Double(max(all, 1))) }
    }
    private func apply(_ i: Int, _ j: Int, _ t: Float) {
        guard let c = clip else { return }
        for p in parts {
            if !p.joints.isEmpty {
                var J = p.model.jointTransforms
                for (k, s) in p.joints.enumerated() where s >= 0 { let q = Quat.slerp(c.rotations[i][s], c.rotations[j][s], t); J[k].rotation = simd_quatf(ix: q.v.x, iy: q.v.y, iz: q.v.z, r: q.w) }
                p.model.jointTransforms = J
            }
            if !p.face.isEmpty {
                var W = p.model.blendWeights
                for (a, set) in p.face.enumerated() where a < W.count { for s in set where s.slot < W[a].count { if let v = c.face[s.name] { W[a][s.slot] = v[i] + (v[j] - v[i]) * t } } }
                p.model.blendWeights = W
            }
        }
    }
    /// نبعد الكاميرا في الشاشات الطويلة عشان الذراعين ما تنقص
    func frame(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let d = max(2.7, (avatar == "Fahd" ? 0.98 : 0.88) / (0.425 * Float(size.width / size.height)))
        camera.look(at: [0, 0.42, 0], from: [0, 0.45, d], relativeTo: nil)
    }
    func addCamera(to parent: Entity) { camera.camera.fieldOfViewInDegrees = 24; if camera.parent == nil { parent.addChild(camera) } }

    /// الشماغ طبقة قماش وحدة: الملف يخفي وجهها الداخلي فيبان الثوب الأبيض من وراه. نرسمه من الجهتين
    private func showInnerSide(of models: [ModelEntity]) {
        for m in models {
            guard var model = m.model else { continue }
            model.materials = model.materials.map { mat in
                guard var p = mat as? PhysicallyBasedMaterial, (mat.name ?? "").localizedCaseInsensitiveContains("Shemagh") else { return mat }
                p.faceCulling = .none; return p
            }
            m.model = model
        }
    }
    private func collect(_ e: Entity, _ out: inout [ModelEntity]) { if let m = e as? ModelEntity { out.append(m) }; for c in e.children { collect(c, &out) } }
    private static func leaf(_ p: String) -> String { p.split(separator: "/").last.map(String.init) ?? p }
    private static func parent(_ p: String) -> String { p.split(separator: "/").dropLast().joined(separator: "/") }
}

// MARK: - قراءة إشارات التطبيق (AvatarWeb/signs/m)

nonisolated enum SignFile {
    nonisolated private struct Raw: Decodable {
        nonisolated struct Full: Decodable { let w: Double?, h: Double?, pose: [[Float]]?, face: [[Float]]?, lh: [[Float]]?, rh: [[Float]]? }
        let fps: Double?, w: Double?, h: Double?
        let f: [[[Double]?]]?          // الصيغة المختصرة: [جسم، يسار، يمين، عمق] × 1000
        let frames: [Full]?
        let exact: Bool?, nudge: [Nudge]?
    }
    /// ["Left", من, إلى, x, y, z]
    nonisolated private struct Nudge: Decodable {
        var side = "", v: [Double] = []
        init(from d: Decoder) throws { var c = try d.unkeyedContainer(); side = try c.decode(String.self); while !c.isAtEnd { v.append(try c.decode(Double.self)) } }
        func weight(_ i: Int) -> Float {
            func s(_ a: Double, _ b: Double) -> Double { let t = min(1, max(0, (Double(i) - a) / (b - a))); return t * t * (3 - 2 * t) }
            return v.count > 3 ? Float(s(v[0] - 6, v[0]) * (1 - s(v[1], v[1] + 6))) : 0
        }
    }
    nonisolated struct Missing: LocalizedError { let id: String; var errorDescription: String? { "ما لقيت ملف الإشارة \(id)" } }

    static func url(_ id: String) -> URL? {
        if let root = Bundle.main.url(forResource: "AvatarWeb", withExtension: nil) {
            let u = root.appendingPathComponent("signs/m/\(id).json")
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        return Bundle.main.url(forResource: id, withExtension: "json")
    }
    static func clip(_ id: String, _ sk: SignSkeleton, _ opt: SignRetargeter.Options = .init()) throws -> SignClip {
        guard let u = url(id) else { throw Missing(id: id) }
        return try SignRetargeter(skeleton: sk, options: opt).retarget(pose(Data(contentsOf: u)))
    }
    /// يرجّع الإشارة بنسبة صحيحة و25 إطار بالثانية وبدون وقفة الراحة في البداية والنهاية
    static func pose(_ data: Data) throws -> SignPose {
        let r = try JSONDecoder().decode(Raw.self, from: data); var fr: [SignPose.Frame] = []
        func pts(_ a: [Double]?, _ n: Int, _ k: Double) -> [[Float]]? {
            guard let a = a, a.count >= n else { return nil }
            return stride(from: 0, to: a.count - n + 1, by: n).map { [Float(a[$0] / 1000), Float(a[$0 + 1] / 1000 * k), n > 2 ? Float(a[$0 + 2] / 1000) : 0] }
        }
        if let f = r.f {
            let k = (r.h ?? 1) / max(r.w ?? 1, 1e-6)
            fr = f.map { g in
                func at(_ i: Int) -> [Double]? { i < g.count ? g[i] : nil }
                func hand(_ a: [Double]?) -> [[Float]]? { pts(a, a?.count == 63 ? 3 : 2, k) }
                return SignPose.Frame(pose: pts(at(0), 2, k), face: nil, lh: hand(at(1)), rh: hand(at(2)))
            }
        } else if let f = r.frames {
            fr = f.map { g in
                let k = Float((g.h ?? 1) / max(g.w ?? 1, 1e-6))
                func sq(_ p: [[Float]]?) -> [[Float]]? { p?.map { q in var q = q; if q.count > 1 { q[1] *= k }; return q } }
                return SignPose.Frame(pose: sq(g.pose), face: sq(g.face), lh: sq(g.lh), rh: sq(g.rh))
            }
        }
        var nd = fr.indices.map { i -> SignNudge in
            var o = SignNudge()
            for n in r.nudge ?? [] {
                let t = n.weight(i); if t == 0 { continue }
                let d = V3(Float(n.v[2]), Float(n.v[3]), n.v.count > 4 ? Float(n.v[4]) : 0) * t
                if n.side == "Left" { o.left += d } else if n.side == "Right" { o.right += d } else if n.side == "Head" { o.head += d.x }
            }
            return o
        }
        let fps = r.fps ?? 25
        if abs(fps - 25) >= 0.5, !fr.isEmpty {
            let n = max(1, Int((Double(fr.count) * 25 / fps).rounded())), pick = (0..<n).map { min(fr.count - 1, Int((Double($0) * fps / 25).rounded())) }
            fr = pick.map { [fr] in fr[$0] }; nd = pick.map { [nd] in nd[$0] }
        }
        let keep = trim(fr); return SignPose(fps: 25, text: nil, frames: Array(fr[keep]), exact: r.exact ?? false, nudges: Array(nd[keep]))
    }
    private static func trim(_ fr: [SignPose.Frame]) -> Range<Int> {
        func active(_ f: SignPose.Frame) -> Bool {
            guard let p = f.pose, p.count > 24 else { return false }
            let hip = (p[23][1] + p[24][1]) / 2, sw = hypot(p[11][0] - p[12][0], p[11][1] - p[12][1]), t = max(0.6 * sw, hip - (p[11][1] + p[12][1]) / 2)
            return min(p[15][1], p[16][1]) < hip - 0.5 * t
        }
        guard fr.count >= 20, let a = fr.firstIndex(where: active), let b = fr.lastIndex(where: active), b - a >= 8 else { return 0..<fr.count }
        return max(0, a - 2)..<min(fr.count, b + 3)
    }
    /// يلصق الإشارات ورا بعض مع انتقال ناعم، ويرجّع بداية كل إشارة
    static func join(_ c: [SignClip], blend: Int = 7) -> (SignClip, [Int]) {
        guard var o = c.first else { return (SignClip(fps: 25, names: [], rotations: [], face: [:]), []) }
        var starts = [0]
        for n in c.dropFirst() {
            if let a = o.rotations.last, let b = n.rotations.first {
                for i in 1...blend {
                    let x = Float(i) / Float(blend + 1), t = x * x * (3 - 2 * x)
                    o.rotations.append(a.indices.map { Quat.slerp(a[$0], b[$0], t) })
                    for (k, v) in n.face { if let p = o.face[k]?.last, let q = v.first { o.face[k]?.append(p + (q - p) * t) } }
                }
            }
            starts.append(o.rotations.count); o.rotations += n.rotations
            for (k, v) in n.face { o.face[k]? += v }
        }
        return (o, starts)
    }
}

// MARK: - الواجهة

struct NouraSignView: View {
    @ObservedObject var player: SignAvatarPlayer
    @State private var updates: EventSubscription?

    var body: some View {
        RealityView { content in
            content.camera = .virtual          // عرض عادي بدون كاميرا الجوال
            content.add(player.root)
            player.addCamera(to: player.root)
            for (p, power) in [(SIMD3<Float>(-1.3, 1.7, 2.3), Float(2600)), (SIMD3<Float>(1.6, 1.0, 2.2), Float(1400))] {
                let l = DirectionalLight(); l.light.intensity = power; l.look(at: [0, 0.4, 0], from: p, relativeTo: nil); content.add(l)
            }
            updates = content.subscribe(to: SceneEvents.Update.self) { e in
                let dt = e.deltaTime; MainActor.assumeIsolated { player.tick(dt) }
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { player.frame($0) }
        .overlay { if !player.isReady && player.message == nil { ProgressView() } }
        .overlay(alignment: .top) { if player.isPreparing { ProgressView("يجهّز الإشارة…").padding(12).background(.thinMaterial, in: Capsule()).padding() } }
        .overlay(alignment: .bottom) { if let m = player.message { Text(m).font(.footnote).padding(8).background(.thinMaterial, in: Capsule()).padding() } }
        .environment(\.layoutDirection, .leftToRight)      // عشان ما تنعكس اليد اليمين واليسار
        .task { await player.load() }
    }
}

/// شاشة تجربة: تشغّل result.json الموجود داخل التطبيق
struct SignAvatarDemo: View {
    @StateObject private var player = SignAvatarPlayer()
    var body: some View {
        VStack {
            NouraSignView(player: player)
            Button("شغّل الإشارة") { Task { await player.play(file: "result") } }
                .buttonStyle(.borderedProminent).disabled(!player.isReady || player.isPreparing).padding()
        }
    }
}
