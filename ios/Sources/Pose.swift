import Foundation

enum Scene: String, Codable, CaseIterable, Identifiable {
    case outdoors = "Outdoors", city = "City", cafe = "Café", beach = "Beach", indoors = "Indoors"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .outdoors: return "leaf"
        case .city: return "building.2"
        case .cafe: return "cup.and.saucer"
        case .beach: return "water.waves"
        case .indoors: return "house"
        }
    }
}

struct Pose: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let scene: [Scene]
    let tag: String
    let premium: Bool
    let tip: String
    let points: [[Double]]
    let color: String
    let collection: PoseCollection
    let asset: String
    let mood: String
    let trend: String
    let seated: Bool
    let targets: [String: [Double]]

    static func loadCatalog(bundle: Bundle = .main) throws -> [Pose] {
        guard let url = bundle.url(forResource: "poses", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let poses = try JSONDecoder().decode([Pose].self, from: Data(contentsOf: url))
        guard !poses.isEmpty, Set(poses.map(\.id)).count == poses.count,
              poses.allSatisfy({ pose in
                  !pose.asset.isEmpty && pose.targets.count >= 8 && pose.targets.values.allSatisfy { $0.count == 2 && $0.allSatisfy { $0.isFinite && (0...1).contains($0) } }
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return poses
    }

    static func recommendations(from poses: [Pose], scene: Scene) -> [Pose] {
        poses.filter { $0.scene.contains(scene) } + poses.filter { !$0.scene.contains(scene) }
    }
}

enum PoseCollection: String, Codable, CaseIterable, Identifiable {
    case all = "All", women = "Women", men = "Men"
    var id: String { rawValue }
}

enum PoseMood: String, CaseIterable, Identifiable {
    case effortless = "Effortless", editorial = "Editorial", playful = "Playful"
    var id: String { rawValue }
}

struct RankedPose: Identifiable {
    let pose: Pose
    let score: Double
    let reason: String
    var id: String { pose.id }
}

enum PoseRanker {
    static func rank(_ poses: [Pose], scene: Scene, collection: PoseCollection, mood: PoseMood, seatedOnly: Bool, recent: [String] = []) -> [RankedPose] {
        poses.filter { (collection == .all || $0.collection == collection) && (!seatedOnly || $0.seated) }.map { pose in
            let sceneMatch = pose.scene.contains(scene)
            let moodMatch = pose.mood == mood.rawValue
            let recencyPenalty = recent.contains(pose.id) ? 0.18 : 0
            let score = (sceneMatch ? 0.55 : 0.15) + (moodMatch ? 0.25 : 0.05) + 0.15 - recencyPenalty
            let reason = sceneMatch ? "Works with your \(scene.rawValue.lowercased()) setting" : "A fresh angle to try"
            return RankedPose(pose: pose, score: score, reason: reason)
        }.sorted { $0.score == $1.score ? $0.id < $1.id : $0.score > $1.score }
    }
}

struct SceneReading: Equatable {
    let scene: Scene?
    let confidence: Float
    let light: String
}

enum SceneResolver {
    // Vision labels are mapped only to surroundings. No demographic labels are used.
    static let keywords: [(Scene, [String])] = [
        (.beach, ["beach", "seashore", "coast", "ocean", "sand", "seaside"]),
        (.cafe, ["cafe", "coffee", "restaurant", "dining", "bistro"]),
        (.city, ["street", "urban", "building", "skyscraper", "city", "architecture"]),
        (.outdoors, ["forest", "tree", "park", "garden", "grass", "mountain", "outdoor", "nature"]),
        (.indoors, ["indoor", "living_room", "bedroom", "furniture", "office", "interior"])
    ]
    static func resolve(labels: [(String, Float)]) -> (Scene, Float)? {
        for (label, confidence) in labels.sorted(by: { $0.1 > $1.1 }) where confidence >= 0.3 {
            let words = label.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
            for (scene, keys) in keywords where keys.contains(where: { key in
                words.contains(key) || (key.contains("_") && label.lowercased().contains(key))
            }) { return (scene, confidence) }
        }
        return nil
    }
    static func lightLabel(_ luma: Double) -> String {
        luma < 65 ? "Low light · move toward a window" : luma > 205 ? "Bright light · try open shade" : "Balanced light · looking good"
    }
}
