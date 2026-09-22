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
    var subjects: [[String: Joint]] = []
    static let empty = BodyReading()
}

struct PoseFeedback: Equatable {
    let title: String
    let detail: String
    let progress: Double
    let aligned: Bool
    static let waiting = PoseFeedback(title: "Step into the frame", detail: "Keep your full body visible for live guidance.", progress: 0, aligned: false)
}
