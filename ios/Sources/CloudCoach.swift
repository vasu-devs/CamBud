import Foundation
import Observation

struct DecisionContext: Codable, Equatable {
    let scene: String
    let collection: String
    let mood: String
    let seatedOnly: Bool
    let recent: [String]
}

struct CloudSuggestion: Decodable {
    let poseId: String
    let source: String
    let reason: String
}

@MainActor @Observable
final class CloudCoach {
    var enabled = false
    private(set) var suggestion: CloudSuggestion?
    private(set) var context: DecisionContext?
    private var lastRequest = Date.distantPast
    private let endpoint: URL?
    private let sessionToken: String?
    var configured: Bool { endpoint != nil && sessionToken != nil }

    // Private build provisioning only. Production needs authenticated, short-lived
    // backend sessions. Provider keys must never be put in Info.plist or the app.
    init() {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if let raw = env["CAMBUD_GATEWAY_URL"], let url = URL(string: raw), url.scheme == "https", url.host != nil {
            endpoint = url
        } else { endpoint = nil }
        sessionToken = env["CAMBUD_GATEWAY_SESSION"]
        #else
        endpoint = nil
        sessionToken = nil
        #endif
    }

    func clear() { suggestion = nil; context = nil }

    func suggest(_ input: DecisionContext, candidates: [Pose]) async {
        clear()
        guard enabled, let endpoint, let sessionToken, Date().timeIntervalSince(lastRequest) >= 20 else { return }
        lastRequest = Date()
        do {
            var request = URLRequest(url: endpoint, timeoutInterval: 5)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(sessionToken)", forHTTPHeaderField: "Authorization")
            request.httpBody = try JSONEncoder().encode(input)
            let configuration = URLSessionConfiguration.ephemeral
            let session = URLSession(configuration: configuration)
            defer { session.invalidateAndCancel() }
            let (data, response) = try await session.data(for: request)
            guard !Task.isCancelled, enabled, (response as? HTTPURLResponse)?.statusCode == 200, data.count < 4096 else { return }
            let value = try JSONDecoder().decode(CloudSuggestion.self, from: data)
            guard candidates.contains(where: { $0.id == value.poseId }), ["local", "jev", "reasoning"].contains(value.source) else { return }
            suggestion = value
            context = input
        } catch { /* On-device ranking stays available offline and on timeout. */ }
    }
}
