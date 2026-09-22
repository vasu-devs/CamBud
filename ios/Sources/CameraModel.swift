import AVFoundation
import Observation
import UIKit

@MainActor @Observable
final class CameraModel {
    let engine = CameraEngine()
    var running = false
    var starting = false
    var front = false
    var message: String?
    var reading = SceneReading(scene: nil, confidence: 0, light: "Finding your light…")
    var countdown = 0
    var capturing = false
    var captureData: Data?
    var needsSettings = false
    var body = BodyReading.empty
    private var wantsCamera = false
    private var permissionGeneration = 0
    private var countdownTask: Task<Void, Never>?
    private var countdownGeneration = 0

    init() {
        engine.onState = { [weak self] running, message in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.running = running && self.wantsCamera
                self.starting = false
                if !self.wantsCamera && running { self.engine.stop() }
                if let message { self.message = message }
            }
        }
        engine.onReading = { [weak self] reading in
            Task { @MainActor [weak self] in
                guard let self, self.wantsCamera else { return }
                self.reading = reading
            }
        }
        engine.onBody = { [weak self] reading in
            Task { @MainActor [weak self] in
                guard let self, self.wantsCamera else { return }
                // Compare anatomical joints in the unmirrored analysis frame.
                // Only the preview/photo and reference rendering mirror for selfies.
                self.body = reading
            }
        }
        engine.onPhoto = { [weak self] result in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.capturing = false
                switch result {
                case .success(let data): self.captureData = data
                case .failure(let error): self.message = error.localizedDescription
                }
            }
        }
    }

    func start() async {
        guard !starting else { return }
        wantsCamera = true
        starting = true
        permissionGeneration += 1
        let generation = permissionGeneration
        let authorized: Bool
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: authorized = true
        case .notDetermined: authorized = await AVCaptureDevice.requestAccess(for: .video)
        default: authorized = false
        }
        guard wantsCamera, generation == permissionGeneration else { return }
        needsSettings = !authorized
        guard authorized else {
            starting = false
            message = "Allow camera access in Settings to see pose guides over your live camera. You can still browse poses."
            return
        }
        engine.start(front: front)
    }

    func stop() {
        wantsCamera = false
        permissionGeneration += 1
        starting = false
        running = false
        body = .empty
        cancelCountdown()
        engine.stop()
    }

    func flip() async {
        guard !capturing else { return }
        cancelCountdown()
        front.toggle()
        await start()
    }

    func capture(after seconds: Int) {
        guard running, !capturing, countdown == 0 else { return }
        countdownGeneration += 1
        let generation = countdownGeneration
        countdownTask = Task { [weak self] in
            guard let self, !Task.isCancelled, generation == self.countdownGeneration else { return }
            defer { if generation == self.countdownGeneration { self.countdown = 0 } }
            for remaining in (1...max(1, seconds)).reversed() where seconds > 0 {
                self.countdown = remaining
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard !Task.isCancelled, self.running else { return }
            }
            self.countdown = 0
            guard !Task.isCancelled, self.running else { return }
            self.capturing = true
            self.engine.capture(front: self.front)
        }
    }

    func cancelCountdown() {
        countdownGeneration += 1
        countdownTask?.cancel()
        countdownTask = nil
        countdown = 0
    }
}
