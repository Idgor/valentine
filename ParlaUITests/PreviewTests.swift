import XCTest

@MainActor final class PreviewTests: XCTestCase {
    private let app = XCUIApplication()

    private func tap(_ id: String, timeout: Double = 5, file: StaticString = #filePath, line: UInt = #line) {
        let item = app.buttons[id].firstMatch
        guard item.exists || item.waitForExistence(timeout: timeout) else {
            XCTFail("Missing button \(id)", file: file, line: line)
            return
        }
        item.tap()
    }

    private func finishIntroduction() {
        tap("next")
        tap("interest.english")
        tap("introClose")
    }

    private func shot(_ id: String) {
        let fixtures = NSPredicate(format: "label CONTAINS[c] 'demo' OR label CONTAINS[c] 'no real charges' OR label CONTAINS[c] 'preview only'")
        XCTAssertFalse(app.staticTexts.containing(fixtures).firstMatch.exists)
        XCTAssertFalse(app.buttons["resetDemo"].exists)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = id
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testIntroductionTopicsAndPreview() {
        continueAfterFailure = false
        app.launchArguments = ["--preview-test"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Meet Mira"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Your AI conversation partner."].exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'AI PREVIEW' OR label CONTAINS[c] 'glad you'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Skip"].exists)
        let continueFrame = app.buttons["next"].frame
        shot("Intro")
        tap("next")
        XCTAssertTrue(app.buttons["interest.english"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["I’d like to…"].exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'brings'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Skip"].exists)
        shot("Choice")
        tap("interest.english")
        XCTAssertTrue(app.buttons["introBuy"].waitForExistence(timeout: 4))
        XCTAssertEqual(continueFrame, app.buttons["introBuy"].frame)
        XCTAssertEqual(app.staticTexts["introAllowance"].label, "10 minutes per week")
        XCTAssertFalse(app.staticTexts["Unlimited chat"].exists)
        tap("introBack")
        tap("interest.english")
        tap("introClose")
        XCTAssertTrue(app.buttons["topics"].waitForExistence(timeout: 4))
        shot("Home")
        tap("topics")
        let cafe = app.buttons["topic.cafe"].firstMatch
        XCTAssertTrue(cafe.waitForExistence(timeout: 4))
        XCTAssertLessThan(cafe.frame.minY, app.buttons["topic.rewind"].firstMatch.frame.minY)
        shot("Topics")
        tap("filter.imagination")
        XCTAssertTrue(app.buttons["topic.door"].waitForExistence(timeout: 4))
        XCTAssertFalse(cafe.exists)
        tap("filter.english")
        tap("topic.cafe")
        tap("Cancel")
        tap("balance")
        tap("weekly")
        XCTAssertTrue(app.buttons["weekly"].isSelected)
        XCTAssertFalse(app.buttons["monthly"].exists)
        XCTAssertFalse(app.buttons["yearly"].exists)
        XCTAssertTrue(app.buttons["weekly"].label.contains("10 minutes per week"))
        shot("Plus")
        tap("buy")
        XCTAssertTrue(app.alerts.staticTexts.containing(
            NSPredicate(format: "label CONTAINS '10 minutes per week'")).firstMatch.waitForExistence(timeout: 4))
        tap("Confirm demo")
        XCTAssertTrue(app.buttons["finishPurchase"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["bucket.included"].label, "10:00")
        tap("finishPurchase")
        XCTAssertTrue(app.buttons["balance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["balance"].label.contains("11:30"))
        tap("settings")
        XCTAssertTrue(app.buttons["replayIntro"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Manage subscription"].exists)
        shot("Settings")
        tap("restore")
        tap("OK")
        tap("Personalize Mira")
        XCTAssertTrue(app.textFields["nickname"].waitForExistence(timeout: 5))
        shot("Preferences")
        app.navigationBars.buttons.firstMatch.tap()
        tap("replayIntro")
        XCTAssertTrue(app.staticTexts["Meet Mira"].waitForExistence(timeout: 5))
        tap("next")
        tap("interest.english")
        tap("next")
        tap("call")
        tap("Cancel")
        XCTAssertTrue(app.buttons["topics"].waitForExistence(timeout: 4))
    }

    #if DEBUG && targetEnvironment(simulator)
    func testHomeToVoiceAfterChoosingAnInterest() {
        continueAfterFailure = false
        app.launchArguments = ["--experience-preview"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Meet Mira"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Sound on"].exists)
        tap("next")
        tap("interest.english")
        XCTAssertTrue(app.buttons["introBuy"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Sound on"].exists)
        XCTAssertTrue(app.staticTexts["introAllowance"].isHittable)
        tap("introClose")
        XCTAssertTrue(app.buttons["voiceCall"].waitForExistence(timeout: 5))
        tap("voiceCall")
        XCTAssertTrue(app.staticTexts["Before your first voice call"].waitForExistence(timeout: 4))
        shot("VoiceConsentHome")
        tap("Agree & call")
        XCTAssertTrue(app.buttons["Mute"].waitForExistence(timeout: 4))
        shot("HomeVoice")
        tap("hangup")
        XCTAssertTrue(app.buttons["home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["continueInChat"].exists)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Back home'")).count, 1)
        tap("home")
        XCTAssertTrue(app.buttons["chat"].waitForExistence(timeout: 5))
    }

    func testMessagePreviewRequiresOptInAndReadingClearsTheBadge() {
        continueAfterFailure = false
        app.launchArguments = ["--experience-preview", "--incoming-preview"]
        app.launch()
        finishIntroduction()
        tap("chat")
        tap("agreeChat")
        XCTAssertTrue(app.staticTexts["How did last night go?"].waitForExistence(timeout: 5))
        tap("closeChat")
        let chat = app.buttons["chat"].firstMatch
        let badge = app.buttons.matching(NSPredicate(format: "identifier == 'chat' AND value == 'New message'")).firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        let preview = app.buttons["unreadPreview"].firstMatch
        XCTAssertFalse(preview.exists)
        shot("Unread")
        tap("settings")
        let toggle = app.switches["homePreview"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        tap("Done")
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertTrue(preview.label.contains("How was your coffee date?"))
        shot("MessagePreview")
        tap("unreadPreview")
        XCTAssertTrue(app.staticTexts["How was your coffee date?"].waitForExistence(timeout: 5))
        let field = app.descendants(matching: .any)["message"].firstMatch
        field.tap()
        field.typeText("Great!")
        tap("send")
        XCTAssertTrue(app.descendants(matching: .any)["typingIndicator"].firstMatch.waitForExistence(timeout: 2))
        shot("Typing")
        XCTAssertTrue(app.staticTexts["Oh, nice! Tell me more."].waitForExistence(timeout: 6))
        tap("closeChat")
        XCTAssertTrue(chat.waitForExistence(timeout: 5))
        XCTAssertFalse(preview.waitForExistence(timeout: 1))
        XCTAssertNotEqual(chat.value as? String, "New message")
    }

    func testOnboardingPurchaseAndChat() {
        continueAfterFailure = false
        app.launchArguments = ["--experience-preview"]
        app.launch()
        tap("next")
        tap("interest.english")
        XCTAssertTrue(app.buttons["introBuy"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["introAllowance"].label, "10 minutes per week")
        XCTAssertEqual(app.staticTexts["introPrice"].label, "$5.99 per week")
        XCTAssertTrue(app.staticTexts["Unlimited chat"].exists)
        shot("Paywall")
        tap("introBuy")
        tap("Cancel")
        tap("introRestore")
        tap("OK")
        tap("introBuy")
        tap("Confirm demo")
        XCTAssertTrue(app.buttons["balance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["balance"].label.contains("11:30"))
        XCTAssertTrue(app.buttons["voiceCall"].exists)
        XCTAssertTrue(app.buttons["call"].exists)
        shot("ProHome")
        tap("chat")
        tap("agreeChat")
        XCTAssertTrue(app.staticTexts["How did last night go?"].waitForExistence(timeout: 5))
        let message = app.descendants(matching: .any)["message"].firstMatch
        message.tap()
        message.typeText("We made plans for Friday!")
        tap("send")
        XCTAssertTrue(app.staticTexts["Oh, nice! Tell me more."].waitForExistence(timeout: 5))
        shot("ProChat")
        tap("chatBalance")
        XCTAssertTrue(app.buttons["closeStore"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["timeLeft"].label, "11:30")
        shot("ProBalance")
        tap("closeStore")
        tap("closeChat")
        tap("settings")
        XCTAssertTrue(app.buttons["openStore"].waitForExistence(timeout: 5))
        shot("AccountSettings")
        if !app.buttons["replayIntro"].exists { app.swipeUp() }
        tap("replayIntro")
        tap("next")
        tap("interest.english")
        XCTAssertTrue(app.staticTexts["Ready to talk?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["introBuy"].exists)
        tap("next")
        XCTAssertTrue(app.buttons["balance"].waitForExistence(timeout: 5))
    }

    func testContinueChatWithoutMinutes() {
        continueAfterFailure = false
        app.launchArguments = ["--experience-preview"]
        app.launch()
        finishIntroduction()
        XCTAssertTrue(app.buttons["voiceCall"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'Up to' OR label CONTAINS[c] 'first-call credit' OR label == 'Camera off'")).firstMatch.exists)
        shot("ExperienceHome")
        tap("balance")
        XCTAssertTrue(app.buttons["weekly"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["weekly"].label.contains("10 minutes per week"))
        shot("ProOffer")
        tap("closeStore")
        tap("call")
        XCTAssertTrue(app.staticTexts["Before your first call"].waitForExistence(timeout: 5))
        shot("VideoConsent")
        tap("Agree & call")
        XCTAssertTrue(app.buttons["continueInChat"].waitForExistence(timeout: 4))
        shot("EndOfTrial")
        tap("continueInChat")
        tap("agreeChat")
        XCTAssertTrue(app.staticTexts["How did last night go?"].waitForExistence(timeout: 5))
        let field = app.descendants(matching: .any)["message"].firstMatch
        field.tap()
        field.typeText("Great")
        tap("send")
        XCTAssertTrue(app.staticTexts["Oh, nice! Tell me more."].waitForExistence(timeout: 5))
        tap("closeChat")
        XCTAssertTrue(app.buttons["chat"].waitForExistence(timeout: 4))
        shot("ChatWithoutMinutes")
        tap("call")
        XCTAssertTrue(app.staticTexts["callOffer"].waitForExistence(timeout: 5))
        shot("OutOfTime")
        tap("callAlternative")
        XCTAssertTrue(app.buttons["closeChat"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    func testShortBalanceOffersVideoInsteadOfStartingVoice() {
        continueAfterFailure = false
        app.launchArguments = ["--experience-preview", "--short-balance"]
        app.launch()
        finishIntroduction()
        tap("voiceCall")
        XCTAssertTrue(app.staticTexts["callOffer"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["callAlternative"].label.contains("video"))
        shot("ShortVoice")
        tap("callAlternative")
        XCTAssertTrue(app.staticTexts["Before your first call"].waitForExistence(timeout: 5))
        tap("Cancel")
        XCTAssertTrue(app.buttons["balance"].label.contains("00:59"))
    }

    func testVoiceFromChatAndFollowUps() {
        continueAfterFailure = false
        app.launchArguments = ["--experience-preview"]
        app.launch()
        finishIntroduction()
        tap("chat")
        tap("agreeChat")
        XCTAssertTrue(app.staticTexts["How did last night go?"].waitForExistence(timeout: 5))
        shot("ChatThread")
        tap("offerMemory")
        let memory = app.switches["memory"].firstMatch
        XCTAssertTrue(memory.waitForExistence(timeout: 5))
        memory.switches.firstMatch.tap()
        tap("Agree & turn on")
        tap("editNote")
        XCTAssertTrue(app.buttons["saveNote"].waitForExistence(timeout: 5))
        shot("EditNote")
        tap("saveNote")
        tap("memoryCheckIns")
        let followUps = app.switches["checkIns"].firstMatch
        XCTAssertTrue(followUps.waitForExistence(timeout: 5))
        followUps.switches.firstMatch.tap()
        tap("Agree & turn on")
        XCTAssertTrue(app.staticTexts["Time zone"].waitForExistence(timeout: 5))
        shot("CheckIns")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Done")
        tap("chatVoiceCall")
        XCTAssertTrue(app.staticTexts["Before your first voice call"].waitForExistence(timeout: 4))
        shot("FirstVoice")
        tap("Agree & call")
        XCTAssertTrue(app.buttons["Mute"].waitForExistence(timeout: 5))
        shot("Voice")
        tap("Mute")
        tap("Unmute")
        tap("hangup")
        XCTAssertTrue(app.buttons["continueInChat"].waitForExistence(timeout: 5))
        tap("home")
        // The first call used the one-time trial, so the home screen offers chat and a top-up.
        XCTAssertTrue(app.buttons["balance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["chat"].exists)
        XCTAssertFalse(app.buttons["voiceCall"].exists)
    }

    func testCheckInOpensChatOnlyAfterConsent() {
        continueAfterFailure = false
        app.launchArguments = ["--backend-preview", "--voice", "--chat", "--open-check-in"]
        app.launch()
        XCTAssertTrue(app.buttons["agreeChat"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["How did last night go?"].exists)
        tap("agreeChat")
        XCTAssertTrue(app.staticTexts["How did last night go?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        tap("closeChat")
        XCTAssertTrue(app.buttons["balance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["balance"].label.contains("20:45"))
    }

    func testManagedUserOverridesLocalDemo() {
        continueAfterFailure = false
        app.launchArguments = ["--backend-preview"]
        app.launch()
        XCTAssertTrue(app.buttons["balance"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["balance"].label.contains("20:45"))
        tap("topics")
        XCTAssertTrue(app.buttons["topic.market"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["topic.cafe"].exists)
        tap("topic.market")
        XCTAssertTrue(app.alerts["Calls paused"].waitForExistence(timeout: 5))
        tap("OK")
        tap("balance")
        XCTAssertTrue(app.buttons["com.nuance.week"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["com.nuance.week"].label.contains("10 minutes per week"))
        XCTAssertFalse(app.buttons["yearly"].exists)
        XCTAssertFalse(app.buttons["buy"].exists)
        XCTAssertFalse(app.buttons["resetDemo"].exists)
        shot("Managed")
        tap("showPacks")
        XCTAssertTrue(app.buttons["com.nuance.30min"].label.contains("30 minutes"))
        XCTAssertFalse(app.buttons["buy"].exists)
        tap("closeStore")
        tap("settings")
        XCTAssertTrue(app.buttons["restore"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["replayIntro"].exists)
        XCTAssertFalse(app.switches["Start with captions"].exists)
        XCTAssertFalse(app.buttons["Personalize Mira"].exists)
    }

    func testVoiceAndVideoAreSeparateChoices() {
        continueAfterFailure = false
        app.launchArguments = ["--backend-preview", "--voice"]
        app.launch()
        XCTAssertTrue(app.buttons["voiceCall"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["call"].exists)
        XCTAssertFalse(app.buttons["voiceCall"].label.contains("02:00"))
        shot("VoiceHome")
        tap("voiceCall")
        XCTAssertTrue(app.staticTexts["Before your first voice call"].waitForExistence(timeout: 4))
        shot("VoiceConsent")
        tap("Agree & call")
        XCTAssertTrue(app.alerts["Offline preview"].waitForExistence(timeout: 4))
        tap("OK")
        tap("topics")
        tap("topic.market")
        XCTAssertTrue(app.buttons["Voice Call"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Video Call"].exists)
    }

    func testChatMemoryAndTheirDeletion() {
        continueAfterFailure = false
        app.launchArguments = ["--backend-preview", "--voice", "--chat"]
        app.launch()
        tap("chat", timeout: 8)
        XCTAssertFalse(app.textFields["message"].exists)
        shot("ChatConsent")
        tap("agreeChat")
        XCTAssertTrue(app.staticTexts["How did last night go?"].waitForExistence(timeout: 5))
        let field = app.descendants(matching: .any)["message"].firstMatch
        field.tap()
        field.typeText("Great")
        tap("send")
        tap("retry")
        XCTAssertTrue(app.staticTexts["Oh, nice! Tell me more."].waitForExistence(timeout: 5))
        shot("Chat")
        field.tap()
        field.typeText("limit")
        tap("send")
        XCTAssertTrue(app.staticTexts["quota"].waitForExistence(timeout: 5))
        shot("ChatQuota")
        tap("offerMemory")
        let memory = app.switches["memory"].firstMatch
        XCTAssertTrue(memory.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Second date on Friday"].exists)
        memory.switches.firstMatch.tap()
        tap("Agree & turn on")
        XCTAssertTrue(app.switches["Use in video calls"].waitForExistence(timeout: 5))
        shot("Memory")
        tap("Done")
        // The chat asks before any call, as the home screen does.
        tap("chatVoiceCall")
        XCTAssertTrue(app.staticTexts["Before your first voice call"].waitForExistence(timeout: 4))
        tap("Cancel")
        tap("closeChat")
        tap("settings")
        if !app.buttons["deleteAll"].firstMatch.isHittable { app.swipeUp() }
        tap("deleteAll")
        app.sheets.buttons["Delete chat & memory"].firstMatch.tap()
        tap("Done")
        tap("chat")
        XCTAssertFalse(app.staticTexts["How did last night go?"].waitForExistence(timeout: 2))
    }

    func testPacksWithoutPlanAndWithPlus() {
        continueAfterFailure = false
        app.launchArguments = ["--preview-test"]
        app.launch()
        finishIntroduction()
        tap("balance")
        tap("showPacks")
        tap("pack.30")
        XCTAssertTrue(app.buttons["pack.30"].isSelected)
        XCTAssertEqual(app.staticTexts["timeLeft"].label, "01:30")
        XCTAssertFalse(app.buttons["pack.10"].exists)
        XCTAssertFalse(app.buttons["pack.60"].exists)
        shot("Packs")
        tap("buy")
        tap("Cancel")
        XCTAssertFalse(app.staticTexts["bucket.extra"].exists)
        XCTAssertFalse(app.staticTexts["bucket.trial"].exists)
        XCTAssertEqual(app.staticTexts["timeLeft"].label, "01:30")
        tap("buy")
        tap("Confirm demo")
        XCTAssertTrue(app.buttons["morePacks"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["bucket.extra"].label, "30:00")
        shot("Added")
        tap("morePacks")
        tap("pack.30")
        tap("buy")
        tap("Confirm demo")
        tap("finishPurchase")
        tap("balance")
        XCTAssertEqual(app.staticTexts["bucket.extra"].label, "60:00")
        tap("weekly")
        tap("buy")
        tap("Confirm demo")
        tap("finishPurchase")
        tap("balance")
        tap("showPlans")
        XCTAssertEqual(app.staticTexts["timeLeft"].label, "71:30")
        XCTAssertEqual(app.staticTexts["planAllowance"].label, "10 minutes per week")
        XCTAssertEqual(app.staticTexts["planRemaining"].label, "10:00 left")
        XCTAssertTrue(app.buttons["addToPlan"].exists)
        XCTAssertFalse(app.buttons["Manage subscription"].exists)
        shot("ActivePlan")
        tap("addToPlan")
        tap("pack.30")
        tap("buy")
        tap("Confirm demo")
        tap("finishPurchase")
        tap("call")
        tap("Agree & call")
        XCTAssertTrue(app.buttons["recapPlus"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["recapPlus"].label.contains("100:00"))
        tap("recapPlus")
        XCTAssertTrue(app.staticTexts["bucket.extra"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["bucket.extra"].label, "90:00")
        XCTAssertFalse(app.staticTexts["bucket.trial"].exists)
        XCTAssertEqual(app.staticTexts["bucket.included"].label, "10:00")
    }

    func testRecapWithOfflineFixture() {
        continueAfterFailure = false
        app.launchArguments = ["--preview-test"]
        app.launch()
        finishIntroduction()
        tap("topics")
        tap("topic.cafe")
        tap("Agree & call")
        XCTAssertTrue(app.staticTexts["Call ended"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["recapPlus"].label.contains("00:00"))
        shot("Recap")
        tap("Good call")
        XCTAssertTrue(app.staticTexts["Thanks for rating!"].waitForExistence(timeout: 4))
        tap("home")
        XCTAssertTrue(app.buttons["topics"].waitForExistence(timeout: 5))
        tap("call")
        XCTAssertTrue(app.buttons["showPacks"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }
    #endif
}
