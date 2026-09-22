import Foundation
import Observation

struct ShadowRig: Codable, Hashable, Identifiable { let id: String; let points: [String: [Double]] }
struct ShadowSlot: Codable, Hashable {
    let x: Double
    let width: Double
    let height: Double
    let foot: Double
    let rig: String
    let mirror: Bool
    func project(_ point: [Double]) -> [Double] {
        [x + ((mirror ? 1 - point[0] : point[0]) - 0.5) * width, foot - height + point[1] * height]
    }
}
struct CompositionPlan: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    let people: Int
    let scenes: [Scene]
    let tip: String
    let slots: [ShadowSlot]
}
struct CompositionCatalog: Codable {
    let version: Int
    let rigs: [ShadowRig]
    let layouts: [CompositionPlan]
    static func load(bundle: Bundle = .main) throws -> Self {
        guard let url = bundle.url(forResource: "compositions", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        let value = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        guard value.version == 1,
              (1...6).allSatisfy({ count in value.layouts.contains { $0.people == count } }),
              Set(value.layouts.map(\.id)).count == value.layouts.count,
              Set(value.rigs.map(\.id)).count == value.rigs.count,
              value.rigs.allSatisfy({ $0.points.count == 13 && $0.points.values.allSatisfy { $0.count == 2 && $0.allSatisfy { $0.isFinite && (0...1).contains($0) } } }),
              value.layouts.allSatisfy({ plan in
                  (1...6).contains(plan.people) && plan.slots.count == plan.people && plan.slots.allSatisfy { slot in
                      value.rigs.contains { $0.id == slot.rig } && slot.width > 0 && slot.height > 0 && abs(slot.width / slot.height - 2.0 / 3.0) < 0.000001 && slot.foot <= 1 && slot.foot >= slot.height && slot.x - slot.width / 2 >= 0 && slot.x + slot.width / 2 <= 1
                  }
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }
    func plans(people: Int, scene: Scene?) -> [CompositionPlan] {
        let options = layouts.filter { $0.people == max(1, min(6, people)) }
        guard let scene else { return options.sorted { $0.scenes.count > $1.scenes.count } }
        return options.filter { $0.scenes.contains(scene) } + options.filter { !$0.scenes.contains(scene) }
    }
}

/// Count/scene changes must persist before moving anyone's target. Freeze during capture.
@MainActor @Observable final class CompositionCoach {
    let catalog: CompositionCatalog
    private(set) var detectedPeople = 0
    private(set) var scene: Scene?
    private(set) var plan: CompositionPlan
    private(set) var feedback = PoseFeedback.waiting
    private var pendingCount = -1
    private var pendingSince = 0.0
    private var pendingScene: Scene?
    private var sceneVotes = 0
    private var variant = 0
    init(catalog: CompositionCatalog) { self.catalog = catalog; plan = catalog.plans(people: 1, scene: nil)[0] }
    var countLabel: String { detectedPeople == 0 ? "Waiting for people" : "\(detectedPeople) \(detectedPeople == 1 ? "person" : "people") detected" }
    func reset() {
        detectedPeople = 0; scene = nil; pendingCount = -1; pendingScene = nil; sceneVotes = 0; variant = 0
        plan = catalog.plans(people: 1, scene: nil)[0]; feedback = .waiting
    }
    func update(body: BodyReading, front: Bool, frozen: Bool, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard !frozen else { return }
        if pendingCount != body.people { pendingCount = body.people; pendingSince = now }
        if body.people != detectedPeople, now - pendingSince >= 0.8 {
            detectedPeople = body.people; variant = 0; choosePlan()
        }
        if body.people != detectedPeople {
            feedback = PoseFeedback(title: "Finding everyone", detail: "Hold the camera steady while the arrangement settles.", progress: 0, aligned: false)
        } else if body.people > 6 {
            feedback = PoseFeedback(title: "A bigger group", detail: "Individual shadows support up to six people. Frame everyone comfortably; you can still take a clean photo.", progress: 0, aligned: false)
        } else { feedback = GroupMatcher.evaluate(body: body, plan: plan, catalog: catalog, front: front) }
    }
    func updateScene(_ value: Scene?, frozen: Bool) {
        guard !frozen else { return }
        if value == pendingScene { sceneVotes += 1 } else { pendingScene = value; sceneVotes = 1 }
        if sceneVotes >= 2, scene != value { scene = value; variant = 0; choosePlan() }
    }
    func anotherIdea() { variant += 1; choosePlan() }
    func applySuggestion(_ id: String) {
        guard let candidate = catalog.plans(people: detectedPeople, scene: scene).first(where: { $0.id == id }) else { return }
        plan = candidate
    }
    private func choosePlan() {
        let choices = catalog.plans(people: detectedPeople, scene: scene)
        plan = choices[variant % choices.count]
    }
}

enum GroupMatcher {
    /// Screen-relative joints preserve position and scale: standing elsewhere must
    /// never count as matching just because a body has the same gesture.
    static func evaluate(body: BodyReading, plan: CompositionPlan, catalog: CompositionCatalog, front: Bool) -> PoseFeedback {
        guard body.people > 0 else { return PoseFeedback(title: "Step into the scene", detail: "A starter shadow is ready. The arrangement adapts when people enter the frame.", progress: 0, aligned: false) }
        guard body.subjects.count == plan.people else { return .waiting }
        func screen(_ joint: Joint) -> Joint {
            let scale = max(0.75 / body.frameAspect, 1)
            let sx = body.frameAspect * scale / 0.75, sy = scale
            return Joint(x: ((front ? 1 - joint.x : joint.x) - 0.5) * sx + 0.5, y: (joint.y - 0.5) * sy + 0.5, confidence: joint.confidence)
        }
        let people = body.subjects.map { $0.mapValues(screen) }.sorted { center($0) < center($1) }
        var total = 0.0
        for (index, subject) in people.enumerated() {
            let slot = plan.slots[index]
            guard let rig = catalog.rigs.first(where: { $0.id == slot.rig }) else { return .waiting }
            let visible = subject.filter { $0.value.confidence >= 0.35 && (0...1).contains($0.value.x) && (0...1).contains($0.value.y) }
            guard visible["leftAnkle"] != nil, visible["rightAnkle"] != nil, visible["leftShoulder"] != nil, visible["rightShoulder"] != nil, visible.count >= 9 else {
                return PoseFeedback(title: "Keep everyone in the frame", detail: "Person \(index + 1): show your shoulders, arms and feet. The photographer may need to step back.", progress: 0.15, aligned: false)
            }
            let cx = center(visible)
            if abs(cx - slot.x) > slot.width * 0.25 {
                return PoseFeedback(title: "Person \(index + 1), move \(cx < slot.x ? "right" : "left") in the preview", detail: "Move toward your numbered shadow, then match its relaxed gesture.", progress: 0.3, aligned: false)
            }
            // Anonymous shadows allow either handedness. Compare the better mapping.
            let errors = [false, true].map { swap -> Double in
                let values = visible.compactMap { name, joint -> Double? in
                    let key = swap ? name.replacingOccurrences(of: "left", with: "TEMP").replacingOccurrences(of: "right", with: "left").replacingOccurrences(of: "TEMP", with: "right") : name
                    guard let point = rig.points[key] else { return nil }
                    let target = slot.project(point)
                    return hypot((joint.x - target[0]) * 0.75, joint.y - target[1]) / slot.height
                }
                return values.reduce(0, +) / Double(max(1, values.count))
            }
            total = max(total, errors.min() ?? 1)
        }
        let progress = max(0, min(1, 1 - total / 0.25))
        return progress > 0.72
            ? PoseFeedback(title: "Everyone is in place", detail: "Close to the shadows. Relax, look toward the lens and capture.", progress: progress, aligned: true)
            : PoseFeedback(title: "Settle into your shadows", detail: plan.tip, progress: progress, aligned: false)
    }
    private static func center(_ joints: [String: Joint]) -> Double {
        let core = ["leftHip", "rightHip", "leftShoulder", "rightShoulder"].compactMap { joints[$0]?.x }
        let points = core.isEmpty ? joints.values.map(\.x) : core
        return points.reduce(0, +) / Double(max(1, points.count))
    }
}
