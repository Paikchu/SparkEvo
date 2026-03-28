//
//  SparkEvoUITests.swift
//  SparkEvoUITests
//
//  Created by max on 2026/3/25.
//

import XCTest

final class SparkEvoUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testLaunchesIntoGalleryAndNavigatesToNewSpark() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertFalse(app.staticTexts["Inspiration Gallery"].exists)
        XCTAssertTrue(app.buttons["idea-card-eco-friendly-cafe"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["new-sparking-button"].exists)

        app.buttons["new-sparking-button"].tap()

        XCTAssertTrue(app.staticTexts["New Sparking"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.textFields["composer-input"].exists)
        XCTAssertFalse(app.buttons["new-sparking-button"].exists)
        XCTAssertTrue(app.buttons["new-sparking-back-button"].exists)

        app.buttons["new-sparking-back-button"].tap()

        XCTAssertTrue(app.buttons["idea-card-eco-friendly-cafe"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["new-sparking-button"].exists)
    }

    @MainActor
    func testTappingGalleryCardShowsEvolutionScreen() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["idea-card-vr-travel-app"].waitForExistence(timeout: 2))

        app.buttons["idea-card-vr-travel-app"].tap()

        XCTAssertTrue(app.staticTexts["VR Travel App"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["detail-back-button"].exists)
        XCTAssertTrue(app.buttons["detail-share-button"].exists)

        app.buttons["detail-back-button"].tap()

        XCTAssertTrue(app.buttons["idea-card-vr-travel-app"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testEcoFriendlyCardOpensMindMapAndRecentSectionIsHidden() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertFalse(app.staticTexts["Recent Mind Maps"].exists)
        XCTAssertTrue(app.buttons["idea-card-eco-friendly-cafe"].waitForExistence(timeout: 2))

        app.buttons["idea-card-eco-friendly-cafe"].tap()

        XCTAssertTrue(app.otherElements["mindmap-detail-screen"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["Eco-friendly Cafe Idea"].exists)
    }

    @MainActor
    func testMindMapComposerLayoutVerification() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["idea-card-eco-friendly-cafe"].waitForExistence(timeout: 2))
        app.buttons["idea-card-eco-friendly-cafe"].tap()

        let input = app.textFields["mindmap-chat-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 2))

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "mindmap-composer-layout"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testGeneratingMindMapOpensDetailAndSupportsNodeActions() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["new-sparking-button"].waitForExistence(timeout: 2))
        app.buttons["new-sparking-button"].tap()

        let composer = app.textFields["composer-input"]
        XCTAssertTrue(composer.waitForExistence(timeout: 2))
        composer.tap()
        composer.typeText("Plan an app for immigrant students")

        let generateButton = app.buttons["generate-mindmap-button"]
        XCTAssertTrue(generateButton.exists)
        generateButton.tap()

        XCTAssertTrue(app.otherElements["mindmap-detail-screen"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.textFields["mindmap-chat-input"].exists)

        let rootNode = app.buttons["mindmap-node-plan-an-app-for-immigrant-students"]
        XCTAssertTrue(rootNode.waitForExistence(timeout: 2))
        rootNode.tap()

        let addChild = app.buttons["selected-node-add-button"]
        XCTAssertTrue(addChild.waitForExistence(timeout: 2))
        addChild.tap()

        let promptInput = app.textFields["prompt-sheet-input"]
        XCTAssertTrue(promptInput.waitForExistence(timeout: 2))
        promptInput.tap()
        promptInput.typeText("Add a launch plan branch")

        let submit = app.buttons["prompt-sheet-submit-button"]
        XCTAssertTrue(submit.exists)
        submit.tap()

        XCTAssertTrue(app.otherElements["mindmap-detail-screen"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["selected-node-add-button"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
