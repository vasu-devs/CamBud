import XCTest

final class CamBudUITests: XCTestCase {
    @MainActor func testCameraFirstAndWalletNavigation() {
        let app = XCUIApplication()
        app.launchArguments = ["--camera-unavailable"]
        app.launch()
        XCTAssertTrue(app.buttons["enable-camera"].waitForExistence(timeout: 5))
        // Simulator has no physical camera. Test the honest camera-off UI here.
        XCTAssertFalse(app.buttons["capture-photo"].isEnabled)
        attach("Camera preview — hardware off")
        app.tabBars.buttons["My moments"].tap()
        XCTAssertTrue(app.staticTexts["Your gallery."].waitForExistence(timeout: 3))
        app.buttons["credit-wallet"].tap()
        XCTAssertTrue(app.staticTexts["wallet-balance"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["com.cambud.photos.50"].exists)
        attach("Photo plans")
    }
    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
