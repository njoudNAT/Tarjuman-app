// SignPose.swift — قراءة result.json (نقاط MediaPipe Holistic)
import Foundation

nonisolated struct SignPose: Decodable {
    nonisolated struct Frame: Decodable {
        let pose: [[Float]]?, face: [[Float]]?, lh: [[Float]]?, rh: [[Float]]?
    }
    let fps: Double
    let text: String?
    var width: Double? = nil, height: Double? = nil      // مقاس الفيديو الأصلي، إذا كان موجود في JSON
    let frames: [Frame]
    // تحسينات ملفات الإشارات (exact و nudge)، تنضاف من SignFile
    var exact = false                    // نقاط اليد فيها عمق حقيقي
    var nudges: [SignNudge] = []         // إزاحة بسيطة لكل إطار، بوحدة عرض الكتف
    private enum CodingKeys: String, CodingKey { case fps, text, width, height, frames }
    /// النقاط مقسومة على عرض وارتفاع الفيديو الأصلي، فإذا كان عريض 16:9 يطلع الجسم ممطوط. هنا نرجّع النسبة الصحيحة
    func squared() -> SignPose {
        let k = Float(1 / aspect); if abs(k - 1) < 0.01 { return self }
        let f = { (p: [[Float]]?) in p.map { $0.map { q in var q = q; if q.count > 1 { q[1] *= k }; return q } } }
        return SignPose(fps: fps, text: text, frames: frames.map { Frame(pose: f($0.pose), face: f($0.face), lh: f($0.lh), rh: f($0.rh)) }, exact: exact, nudges: nudges)
    }
    /// العرض ÷ الارتفاع: من الملف إن وجد، وإلا نستنتجه من شكل الوجه
    var aspect: Double {
        if let w = width, let h = height, w > 0, h > 0 { return w / h }
        let r = frames.compactMap { g -> Float? in
            guard let p = g.face, p.count >= 468 else { return nil }
            let d = { (a: Int, b: Int) in hypot(p[a][0] - p[b][0], p[a][1] - p[b][1]) }, w = d(234, 454); return w > 1e-4 ? d(10, 152) / w : nil
        }
        guard !r.isEmpty else { return 1 }
        let m = Double(percentile(r, 0.5)); return [1, 16.0 / 9, 9.0 / 16].min { abs(log(m / $0 / 1.32)) < abs(log(m / $1 / 1.32)) }!
    }
    static func load(_ url: URL) throws -> SignPose { try JSONDecoder().decode(SignPose.self, from: Data(contentsOf: url)) }
}

nonisolated struct SignNudge { var left = V3(0, 0, 0), right = V3(0, 0, 0), head: Float = 0 }

/// مقاسات الشخصية بالمتر: ارتفاع الأنف عن مفصل الكتف، نصف عرض الصدر، وبروز الصدر والوجه
nonisolated struct SignBody {
    var nose: Float = 0.265, lift: Float = 0.041, width: Float = 0.184, chest: Float = 0.127, headY: Float = 0.26, headR = V3(0.089, 0.154, 0.115)
    static let noura = SignBody()
    static let fahd = SignBody(nose: 0.232, lift: 0.035, width: 0.215, chest: 0.134, headY: 0.225, headR: V3(0.105, 0.15, 0.118))
}

/// هيكل الشخصية كما هو في الملف: التحويل المحلي لكل عظمة في وضعية الراحة
nonisolated struct SignSkeleton {
    var names: [String], parents: [Int], translations: [V3], rotations: [Quat]
}

/// الناتج: دوران محلي كامل لكل عظمة في كل إطار، وأوزان الوجه
nonisolated struct SignClip {
    var fps: Double
    var names: [String]
    var rotations: [[Quat]]
    var face: [String: [Float]]
    var duration: Double { Double(rotations.count) / fps }
}
