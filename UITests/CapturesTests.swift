import XCTest

final class CapturesTests: XCTestCase {
    @MainActor func test01() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Version"].waitForExistence(timeout: 20))
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = "01-diagnostic"
        a.lifetime = .keepAlways
        add(a)
    }
}
