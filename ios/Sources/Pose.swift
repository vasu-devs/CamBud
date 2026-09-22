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
