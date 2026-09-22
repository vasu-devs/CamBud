import Foundation

struct Joint: Equatable, Sendable {
    let x: Double
    let y: Double
    let confidence: Float
}

struct BodyReading: Equatable, Sendable {
    var joints: [String: Joint] = [:]
    var people = 0
    var frameAspect = 0.75
    static let empty = BodyReading()
}

struct PoseFeedback: Equatable {
    let title: String
    let detail: String
    let progress: Double
    let aligned: Bool
    static let waiting = PoseFeedback(title: "Step into the frame", detail: "Keep your full body visible for live guidance.", progress: 0, aligned: false)
}

enum PoseMatcher {
    /// Compare body geometry after translation and scale normalization, not appearance.
    static func evaluate(body: BodyReading, pose: Pose, mirrored: Bool, reference: [String: [Double]]? = nil) -> PoseFeedback {
        guard body.people == 1 else {
            return body.people > 1 ? PoseFeedback(title: "One person at a time", detail: "Solo coaching works best with just you in the frame.", progress: 0, aligned: false) : .waiting
        }
        let visible = body.joints.filter { $0.value.confidence >= 0.35 }
        guard let leftHip = visible["leftHip"], let rightHip = visible["rightHip"], let leftShoulder = visible["leftShoulder"], let rightShoulder = visible["rightShoulder"] else {
            return PoseFeedback(title: "A little more of you", detail: "Make sure your shoulders and hips are visible.", progress: 0, aligned: false)
        }
        let centerX = (leftHip.x + rightHip.x) / 2
        let centerY = (leftHip.y + rightHip.y) / 2
        let shoulderY = (leftShoulder.y + rightShoulder.y) / 2
        let torso = abs(centerY - shoulderY)
        guard torso > 0.055 else { return PoseFeedback(title: "Come a little closer", detail: "Give the camera a clearer view of your pose.", progress: 0, aligned: false) }
        guard visible["leftAnkle"] != nil || visible["rightAnkle"] != nil else {
            return PoseFeedback(title: "Give yourself some room", detail: "Step back until your feet fit comfortably in the frame.", progress: 0.15, aligned: false)
        }
        let target = reference ?? pose.targets
        guard let lh = target["leftHip"], let rh = target["rightHip"], let ls = target["leftShoulder"], let rs = target["rightShoulder"] else { return .waiting }
        let tx = (lh[0] + rh[0]) / 2, ty = (lh[1] + rh[1]) / 2
        let targetTorso = max(0.055, abs(ty - (ls[1] + rs[1]) / 2))
        let names = ["leftWrist", "rightWrist", "leftElbow", "rightElbow", "leftKnee", "rightKnee", "leftAnkle", "rightAnkle"]
        var distances: [(String, Double)] = []
        for name in names {
            let targetName = mirrored ? (name.hasPrefix("left") ? name.replacingOccurrences(of: "left", with: "right") : name.replacingOccurrences(of: "right", with: "left")) : name
            guard let live = visible[name], let desired = target[targetName] else { continue }
            let desiredX = (desired[0] - tx) * (mirrored ? -1 : 1) * (2.0 / 3) / targetTorso
            let desiredY = (desired[1] - ty) / targetTorso
            let dx = (live.x - centerX) * body.frameAspect / torso - desiredX
            let dy = (live.y - centerY) / torso - desiredY
            distances.append((name, hypot(dx, dy)))
        }
        guard distances.count >= 5 else { return PoseFeedback(title: "Keep arms and legs visible", detail: "We need a clearer view before comparing your pose.", progress: 0.2, aligned: false) }
        let mean = distances.map(\.1).reduce(0, +) / Double(distances.count)
        let progress = max(0, min(1, 1 - mean / 1.25))
        if progress > 0.78 { return PoseFeedback(title: "That’s your moment", detail: "Looking close to the guide. Relax, breathe, and capture.", progress: progress, aligned: true) }
        let worst = distances.max { $0.1 < $1.1 }?.0 ?? ""
        return PoseFeedback(title: worst.contains("Wrist") || worst.contains("Elbow") ? "Soften your arms" : "Shift your stance", detail: pose.tip, progress: progress, aligned: false)
    }
}
