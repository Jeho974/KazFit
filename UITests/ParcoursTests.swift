import XCTest

final class ParcoursTests: XCTestCase {
    @MainActor func testOuverture() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Version"].waitForExistence(timeout: 20))
    }
}
