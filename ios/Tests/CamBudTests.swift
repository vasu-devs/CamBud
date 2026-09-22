import XCTest
import UIKit
import ImageIO
import SwiftUI
@testable import CamBud

final class CamBudTests: XCTestCase {
    private func catalog() throws -> CompositionCatalog { try CompositionCatalog.load(bundle: Bundle(for: CameraEngine.self)) }
    func testSceneMappingUsesContextNotPersonalLabels() {
        XCTAssertEqual(SceneResolver.resolve(labels: [("forest", 0.8)])?.0, .outdoors)
        XCTAssertEqual(SceneResolver.resolve(labels: [("beach", 0.7), ("tree", 0.5)])?.0, .beach)
        XCTAssertNil(SceneResolver.resolve(labels: [("male", 0.9), ("female", 0.95)]))
        XCTAssertNil(SceneResolver.resolve(labels: [("street", 0.2)]))
        XCTAssertNil(SceneResolver.resolve(labels: [("sandwich", 0.9)]))
    }
    func testUnknownSceneAndLighting() {
        XCTAssertNil(SceneResolver.resolve(labels: []))
        XCTAssertTrue(SceneResolver.lightLabel(30).contains("Low light"))
        XCTAssertTrue(SceneResolver.lightLabel(128).contains("Balanced light"))
        XCTAssertTrue(SceneResolver.lightLabel(240).contains("Bright light"))
    }
    func testEverySceneAndGroupSizeHasExactlyOneShadowPerPerson() throws {
        let c = try catalog()
        for count in 1...6 { for scene in Scene.allCases {
            let plan = try XCTUnwrap(c.plans(people: count, scene: scene).first)
            XCTAssertEqual(plan.people, count); XCTAssertEqual(plan.slots.count, count)
            XCTAssertTrue(plan.scenes.contains(scene))
            for slot in plan.slots {
                XCTAssertEqual(slot.width * 0.75 / slot.height, 0.5, accuracy: 0.000001, "Body proportions must stay fixed")
                let rig = try XCTUnwrap(c.rigs.first { $0.id == slot.rig })
                for point in rig.points.values { XCTAssertTrue(slot.project(point).allSatisfy { (0...1).contains($0) }) }
            }
        } }
    }
    func testShadowContourHasNoHolesAtOverlappingJoints() throws {
        for rig in try catalog().rigs {
            let path = ShadowFigure(rig: rig).path(in: CGRect(x: 0, y: 0, width: 200, height: 400))
            for name in ["leftShoulder", "rightShoulder", "leftHip", "rightHip", "leftElbow", "rightElbow"] {
                let p = try XCTUnwrap(rig.points[name])
                XCTAssertTrue(path.contains(CGPoint(x: p[0]*200, y: p[1]*400)), "Missing silhouette at \(rig.id) \(name)")
            }
        }
    }
    func testShadowRendererNeverStretchesAnatomy() throws {
        for rig in try catalog().rigs {
            let figure = ShadowFigure(rig: rig)
            let normal = figure.path(in: CGRect(x: 0, y: 0, width: 200, height: 400)).boundingRect
            let narrow = figure.path(in: CGRect(x: 0, y: 0, width: 100, height: 400)).boundingRect
            XCTAssertEqual(normal.width / normal.height, narrow.width / narrow.height, accuracy: 0.000001)
        }
    }
    @MainActor func testPeopleCountStabilizesAndFreezesDuringCountdown() throws {
        let coach = CompositionCoach(catalog: try catalog())
        coach.update(body: BodyReading(people: 2), front: false, frozen: false, now: 0)
        coach.update(body: BodyReading(people: 2), front: false, frozen: false, now: 0.81)
        XCTAssertEqual(coach.plan.people, 2)
        coach.update(body: BodyReading(people: 3), front: false, frozen: false, now: 1)
        coach.update(body: BodyReading(people: 2), front: false, frozen: false, now: 1.2)
        XCTAssertEqual(coach.plan.people, 2, "Brief false detections must not move targets")
        coach.update(body: BodyReading(people: 3), front: false, frozen: true, now: 8)
        XCTAssertEqual(coach.plan.people, 2)
        coach.update(body: BodyReading(people: 3), front: false, frozen: false, now: 9)
        coach.update(body: BodyReading(people: 3), front: false, frozen: false, now: 9.81)
        XCTAssertEqual(coach.plan.people, 3)
        coach.update(body: .empty, front: false, frozen: false, now: 10)
        coach.update(body: .empty, front: false, frozen: false, now: 10.81)
        XCTAssertEqual(coach.detectedPeople, 0)
        XCTAssertFalse(coach.feedback.aligned)
    }
    @MainActor func testSceneChangesRequireStableEvidence() throws {
        let coach = CompositionCoach(catalog: try catalog())
        coach.updateScene(.beach, frozen: false); XCTAssertNil(coach.scene)
        coach.updateScene(.beach, frozen: false); XCTAssertEqual(coach.scene, .beach)
        coach.updateScene(.city, frozen: true); coach.updateScene(.city, frozen: true)
        XCTAssertEqual(coach.scene, .beach)
    }
    private func fittedBody(_ plan: CompositionPlan, _ c: CompositionCatalog) throws -> BodyReading {
        let subjects = try plan.slots.map { slot -> [String: Joint] in
            let rig = try XCTUnwrap(c.rigs.first { $0.id == slot.rig })
            return rig.points.mapValues { p in let q = slot.project(p); return Joint(x: q[0], y: q[1], confidence: 1) }
        }
        return BodyReading(people: subjects.count, subjects: subjects)
    }
    func testGroupMatchingRequiresPositionAndVisibleFeetForEveryPerson() throws {
        let c = try catalog(), plan = try XCTUnwrap(c.plans(people: 3, scene: .city).first)
        let body = try fittedBody(plan, c)
        XCTAssertTrue(GroupMatcher.evaluate(body: body, plan: plan, catalog: c, front: false).aligned)
        var moved = body
        moved.subjects[0] = moved.subjects[0].mapValues { Joint(x: $0.x + 0.12, y: $0.y, confidence: 1) }
        XCTAssertFalse(GroupMatcher.evaluate(body: moved, plan: plan, catalog: c, front: false).aligned)
        var hidden = body
        hidden.subjects[1].removeValue(forKey: "leftAnkle")
        XCTAssertFalse(GroupMatcher.evaluate(body: hidden, plan: plan, catalog: c, front: false).aligned)
        var selfie = body
        selfie.subjects = body.subjects.map { $0.mapValues { Joint(x: 1 - $0.x, y: $0.y, confidence: $0.confidence) } }
        XCTAssertTrue(GroupMatcher.evaluate(body: selfie, plan: plan, catalog: c, front: true).aligned)
    }
    func testUprightPortraitUsesCameraPixelsOnly() throws {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let raw = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 600), format: format).image { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
        }
        let encoded = try PortraitPhoto.encode(XCTUnwrap(raw.jpegData(compressionQuality: 1)))
        let image = try XCTUnwrap(UIImage(data: encoded)?.cgImage)
        XCTAssertEqual(image.width, 450); XCTAssertEqual(image.height, 600)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(encoded as CFData, nil))
        let metadata = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        XCTAssertEqual((metadata[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1, 1)
        // Render the saved sensor image into RGBA: an overlay would contaminate red.
        var pixel = [UInt8](repeating: 0, count: 4)
        try pixel.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        XCTAssertGreaterThan(pixel[0], 240); XCTAssertLessThan(pixel[1], 15); XCTAssertLessThan(pixel[2], 15)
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
    }
    @MainActor func testCountdownCancellation() async {
        let model = CameraModel(); model.running = true; model.capture(after: 10); model.cancelCountdown()
        await Task.yield(); XCTAssertEqual(model.countdown, 0); XCTAssertFalse(model.capturing)
    }
}
