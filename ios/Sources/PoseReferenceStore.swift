import UIKit
import Vision
import Observation

@MainActor @Observable
final class PoseReferenceStore {
    private(set) var targets: [String: [String: [Double]]] = [:]
    private var loaded = false

    /// Use the same Vision detector for the reference and live frame. Manual
    /// catalog landmarks remain a fallback when a garment occludes a joint.
    func load(_ poses: [Pose]) async {
        guard !loaded else { return }
        loaded = true
        let images = poses.compactMap { pose -> (String, CGImage)? in
            guard let image = UIImage(named: pose.asset)?.cgImage else { return nil }
            return (pose.id, image)
        }
        let detected = await Task.detached(priority: .utility) {
            var references: [String: [String: [Double]]] = [:]
            for (id, image) in images {
                let request = VNDetectHumanBodyPoseRequest()
                guard (try? VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])) != nil,
                      let people = request.results, people.count == 1, let person = people.first else { continue }
                var points: [String: [Double]] = [:]
                let names: [(String, VNHumanBodyPoseObservation.JointName)] = [
                    ("leftShoulder", .leftShoulder), ("rightShoulder", .rightShoulder),
                    ("leftHip", .leftHip), ("rightHip", .rightHip),
                    ("leftElbow", .leftElbow), ("rightElbow", .rightElbow),
                    ("leftWrist", .leftWrist), ("rightWrist", .rightWrist),
                    ("leftKnee", .leftKnee), ("rightKnee", .rightKnee),
                    ("leftAnkle", .leftAnkle), ("rightAnkle", .rightAnkle)
                ]
                for (name, joint) in names {
                    if let point = try? person.recognizedPoint(joint), point.confidence >= 0.35 {
                        points[name] = [Double(point.location.x), Double(1 - point.location.y)]
                    }
                }
                if points.count >= 9 && ["leftShoulder", "rightShoulder", "leftHip", "rightHip"].allSatisfy({ points[$0] != nil }) {
                    references[id] = points
                }
            }
            return references
        }.value
        targets = detected
    }
}
