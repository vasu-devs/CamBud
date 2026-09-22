import XCTest
import UIKit
@testable import CamBud

final class CamBudTests: XCTestCase {
    func testSceneMappingUsesContextNotPersonalLabels() {
        XCTAssertEqual(SceneResolver.resolve(labels: [("forest", 0.8)])?.0, .outdoors)
        XCTAssertEqual(SceneResolver.resolve(labels: [("beach", 0.7), ("tree", 0.5)])?.0, .beach)
        XCTAssertNil(SceneResolver.resolve(labels: [("male", 0.9), ("female", 0.95)]))
        XCTAssertNil(SceneResolver.resolve(labels: [("street", 0.2)]))
        XCTAssertNil(SceneResolver.resolve(labels: [("sandwich", 0.9)]))
    }
    func testUnknownSceneFallsBackWithoutInventingConfidence() {
        XCTAssertNil(SceneResolver.resolve(labels: []))
        XCTAssertNil(SceneResolver.resolve(labels: [("object", 0.99)]))
    }
    func testLightAdviceBoundaries() {
        XCTAssertTrue(SceneResolver.lightLabel(30).contains("Low light"))
        XCTAssertTrue(SceneResolver.lightLabel(128).contains("Balanced light"))
        XCTAssertTrue(SceneResolver.lightLabel(240).contains("Bright light"))
    }
    func testCatalogHasFreeChoicesAndValidGuides() throws {
        let poses = try Pose.loadCatalog(bundle: Bundle(for: CameraEngine.self))
        XCTAssertEqual(poses.count, 8)
        XCTAssertEqual(poses.filter { !$0.premium }.count, 4)
        XCTAssertEqual(Set(poses.map(\.id)).count, poses.count)
        for scene in Scene.allCases {
            let sorted = Pose.recommendations(from: poses, scene: scene)
            XCTAssertTrue(try XCTUnwrap(sorted.first).scene.contains(scene))
            XCTAssertTrue(sorted.contains { !$0.premium && $0.scene.contains(scene) })
        }
    }
    func testCollectionsAndSeatedPreferenceAreHardConstraints() throws {
        let poses = try Pose.loadCatalog(bundle: Bundle(for: CameraEngine.self))
        let ranked = PoseRanker.rank(poses, scene: .cafe, collection: .women, mood: .editorial, seatedOnly: true)
        XCTAssertFalse(ranked.isEmpty)
        XCTAssertTrue(ranked.allSatisfy { $0.pose.collection == .women && $0.pose.seated })
        for pose in poses { XCTAssertNotNil(UIImage(named: pose.asset, in: Bundle(for: CameraEngine.self), compatibleWith: nil)) }
    }
    func testMatcherRejectsMissingAndMultiplePeople() throws {
        let pose = try XCTUnwrap(Pose.loadCatalog(bundle: Bundle(for: CameraEngine.self)).first)
        XCTAssertFalse(PoseMatcher.evaluate(body: .empty, pose: pose, mirrored: false).aligned)
        XCTAssertEqual(PoseMatcher.evaluate(body: BodyReading(people: 2), pose: pose, mirrored: false).title, "One person at a time")
        XCTAssertFalse(PoseMatcher.evaluate(body: BodyReading(people: 1), pose: pose, mirrored: false).aligned)
    }
    func testMatcherIsTranslationAndScaleInvariant() throws {
        let pose = try XCTUnwrap(Pose.loadCatalog(bundle: Bundle(for: CameraEngine.self)).first)
        let body = BodyReading(joints: pose.targets.mapValues { Joint(x: $0[0] * 0.7 + 0.15, y: $0[1] * 0.7 + 0.1, confidence: 1) }, people: 1, frameAspect: 2.0 / 3)
        XCTAssertTrue(PoseMatcher.evaluate(body: body, pose: pose, mirrored: false).aligned)
        var missing = body
        missing.joints.removeValue(forKey: "leftAnkle"); missing.joints.removeValue(forKey: "rightAnkle")
        XCTAssertFalse(PoseMatcher.evaluate(body: missing, pose: pose, mirrored: false).aligned)
    }
    func testCreditsAreIdempotentAndRefundsCannotReplay() throws {
        var ledger = CreditLedger()
        ledger.grant(transaction: "purchase-1", credits: 50, revoked: false)
        ledger.grant(transaction: "purchase-1", credits: 50, revoked: false)
        XCTAssertEqual(ledger.balance, 60)
        try ledger.spend(shot: "saved-1"); try ledger.spend(shot: "saved-1")
        XCTAssertEqual(ledger.balance, 59)
        ledger.grant(transaction: "purchase-1", credits: 50, revoked: true)
        ledger.grant(transaction: "purchase-1", credits: 50, revoked: false)
        XCTAssertEqual(ledger.balance, 9)
    }
    func testEmptyWalletCannotGoNegative() throws {
        var ledger = CreditLedger(welcome: 1)
        try ledger.spend(shot: "first")
        XCTAssertThrowsError(try ledger.spend(shot: "second"))
        XCTAssertEqual(ledger.balance, 0)
        XCTAssertEqual(ledger.spentShots, ["first"])
    }
    @MainActor func testCountdownCancellation() async {
        let model = CameraModel()
        model.running = true
        model.capture(after: 10)
        model.cancelCountdown()
        await Task.yield()
        XCTAssertEqual(model.countdown, 0)
        XCTAssertFalse(model.capturing)
    }
    @MainActor func testHumanReferencesCanBeCalibratedByVision() async throws {
        let poses = try Pose.loadCatalog(bundle: Bundle(for: CameraEngine.self))
        let references = PoseReferenceStore()
        await references.load(poses)
        XCTAssertFalse(references.targets.isEmpty, "Vision should detect at least one full-body reference")
        for target in references.targets.values {
            XCTAssertGreaterThanOrEqual(target.count, 9)
            XCTAssertTrue(target.values.allSatisfy { $0.count == 2 && $0.allSatisfy { (0...1).contains($0) } })
        }
    }
}
