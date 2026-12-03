import Cocoa
import FlutterMacOS
import XCTest

@testable import Water_Break

// MARK: - BreakOverlay

final class BreakOverlayTests: XCTestCase {
  private var overlay: BreakOverlay!
  private var actions: [String] = []

  override func setUp() {
    super.setUp()
    overlay = BreakOverlay()
    actions = []
    overlay.onAction = { [unowned self] in self.actions.append($0) }
  }

  override func tearDown() {
    overlay.hide()
    overlay = nil
    super.tearDown()
  }

  private func show() {
    overlay.show(title: "Time for a break", message: "Stretch and sip", snoozeLabel: "Snooze 10 min")
  }

  private func allText(in view: NSView) -> [String] {
    var texts: [String] = []
    if let field = view as? NSTextField { texts.append(field.stringValue) }
    if let button = view as? NSButton, !(view is NSTextField) { texts.append(button.title) }
    for sub in view.subviews { texts += allText(in: sub) }
    return texts
  }

  private func isHighlighted(_ button: NSButton) -> Bool {
    (button.layer?.borderWidth ?? 0) > 0 && button.bezelColor == .controlAccentColor
  }

  private func button(_ choice: BreakOverlay.Choice) -> NSButton {
    overlay.buttonRows[0][choice]!
  }

  private func assertOnlyHighlighted(_ choice: BreakOverlay.Choice, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(overlay.selected, choice, file: file, line: line)
    for row in overlay.buttonRows {
      for (c, b) in row {
        XCTAssertEqual(isHighlighted(b), c == choice, "\(c)", file: file, line: line)
      }
    }
  }

  func testStartsHidden() {
    XCTAssertTrue(overlay.panels.isEmpty)
    XCTAssertTrue(overlay.buttonRows.isEmpty)
  }

  func testShowCreatesOnePanelPerScreenCoveringIt() {
    show()
    XCTAssertEqual(overlay.panels.count, NSScreen.screens.count)
    for (panel, screen) in zip(overlay.panels, NSScreen.screens) {
      XCTAssertEqual(panel.frame, screen.frame)
      XCTAssertTrue(panel.isVisible)
    }
  }

  func testPanelsFloatAboveEverythingOnEverySpace() {
    show()
    for panel in overlay.panels {
      XCTAssertEqual(panel.level, .screenSaver)
      XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
      XCTAssertTrue(panel.collectionBehavior.contains(.fullScreenAuxiliary))
      XCTAssertTrue(panel.collectionBehavior.contains(.stationary))
      XCTAssertTrue(panel.collectionBehavior.contains(.ignoresCycle))
      XCTAssertTrue(panel.styleMask.contains(.borderless))
      XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
      XCTAssertFalse(panel.isOpaque)
      XCTAssertFalse(panel.hidesOnDeactivate)
      XCTAssertFalse(panel.isReleasedWhenClosed)
      XCTAssertEqual(panel.backgroundColor.alphaComponent, 0.55, accuracy: 0.001)
    }
  }

  func testCardShowsTitleMessageAndButtonsLeftToRight() {
    show()
    let texts = allText(in: overlay.panels[0].contentView!)
    XCTAssertTrue(texts.contains("Time for a break"))
    XCTAssertTrue(texts.contains("Stretch and sip"))
    let buttons = texts.filter { ["Skip", "Snooze 10 min", "Hydrated"].contains($0) }
    XCTAssertEqual(buttons, ["Skip", "Snooze 10 min", "Hydrated"])
  }

  func testOneButtonRowPerPanel() {
    show()
    XCTAssertEqual(overlay.buttonRows.count, overlay.panels.count)
    XCTAssertEqual(button(.skip).title, "Skip")
    XCTAssertEqual(button(.snooze).title, "Snooze 10 min")
    XCTAssertEqual(button(.done).title, "Hydrated")
  }

  func testChoicesSendTheDartActionNames() {
    XCTAssertEqual(BreakOverlay.Choice.allCases.map(\.rawValue), ["skip", "snooze", "done"])
  }

  func testHydratedIsHighlightedByDefault() {
    show()
    assertOnlyHighlighted(.done)
  }

  func testLeftArrowMovesLeftOnEveryScreen() {
    show()
    XCTAssertTrue(overlay.handleKey(123))
    assertOnlyHighlighted(.snooze)
    XCTAssertTrue(overlay.handleKey(123))
    assertOnlyHighlighted(.skip)
  }

  func testRightArrowMovesRight() {
    show()
    _ = overlay.handleKey(123)
    _ = overlay.handleKey(123)
    XCTAssertTrue(overlay.handleKey(124))
    assertOnlyHighlighted(.snooze)
    XCTAssertTrue(overlay.handleKey(124))
    assertOnlyHighlighted(.done)
  }

  func testRepeatedArrowsStayAtTheEnds() {
    show()
    for _ in 0..<4 { _ = overlay.handleKey(123) }
    XCTAssertEqual(overlay.selected, .skip)
    for _ in 0..<4 { _ = overlay.handleKey(124) }
    XCTAssertEqual(overlay.selected, .done)
  }

  func testReturnTriggersHydratedByDefault() {
    show()
    XCTAssertTrue(overlay.handleKey(36))
    XCTAssertEqual(actions, ["done"])
  }

  func testReturnTriggersTheSelectedButton() {
    show()
    _ = overlay.handleKey(123)
    _ = overlay.handleKey(36)
    _ = overlay.handleKey(123)
    _ = overlay.handleKey(36)
    XCTAssertEqual(actions, ["snooze", "skip"])
  }

  func testKeypadEnterBehavesLikeReturn() {
    show()
    XCTAssertTrue(overlay.handleKey(76))
    _ = overlay.handleKey(123)
    _ = overlay.handleKey(76)
    XCTAssertEqual(actions, ["done", "snooze"])
  }

  func testOtherKeysAreNotHandled() {
    show()
    for code: UInt16 in [0, 49, 53, 125, 126] {
      XCTAssertFalse(overlay.handleKey(code), "key \(code)")
    }
    XCTAssertTrue(actions.isEmpty)
    XCTAssertEqual(overlay.selected, .done)
  }

  func testClickingButtonsTriggersActions() {
    show()
    button(.done).performClick(nil)
    button(.snooze).performClick(nil)
    button(.skip).performClick(nil)
    XCTAssertEqual(actions, ["done", "snooze", "skip"])
  }

  func testButtonActionsWithoutHandlerDoNothing() {
    overlay.onAction = nil
    overlay.donePressed()
    overlay.snoozePressed()
    overlay.skipPressed()
    XCTAssertTrue(actions.isEmpty)
  }

  func testShowingAgainResetsSelectionToHydrated() {
    show()
    _ = overlay.handleKey(123)
    show()
    XCTAssertEqual(overlay.selected, .done)
    XCTAssertEqual(overlay.panels.count, NSScreen.screens.count)
  }

  func testHideRemovesEverything() {
    show()
    let panels = overlay.panels
    overlay.hide()
    XCTAssertTrue(overlay.panels.isEmpty)
    XCTAssertTrue(overlay.buttonRows.isEmpty)
    for panel in panels { XCTAssertFalse(panel.isVisible) }
  }

  func testHideWhenNotShownIsSafe() {
    overlay.hide()
    XCTAssertTrue(overlay.panels.isEmpty)
  }

  func testScreenChangeWhileShownRebuildsAndKeepsSelection() {
    show()
    _ = overlay.handleKey(123)
    _ = overlay.handleKey(123)
    let before = overlay.panels
    NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
    XCTAssertEqual(overlay.panels.count, NSScreen.screens.count)
    XCTAssertFalse(overlay.panels.first === before.first, "panels are rebuilt")
    assertOnlyHighlighted(.skip)
  }

  func testScreenChangeWhileHiddenDoesNothing() {
    NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
    XCTAssertTrue(overlay.panels.isEmpty)
  }

  func testPanelKeyEventsReachTheOverlay() throws {
    show()
    let panel = overlay.panels[0]
    let event = try XCTUnwrap(NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
      windowNumber: panel.windowNumber, context: nil, characters: "\r",
      charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
    panel.keyDown(with: event)
    XCTAssertEqual(actions, ["done"])
  }
}

// MARK: - KeyablePanel

final class KeyablePanelTests: XCTestCase {
  private func makePanel() -> KeyablePanel {
    KeyablePanel(contentRect: NSRect(x: 0, y: 0, width: 10, height: 10),
                 styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
  }

  private func keyEvent(_ code: UInt16) -> NSEvent {
    NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
      context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false,
      keyCode: code)!
  }

  func testCanBecomeKeyDespiteBeingBorderless() {
    XCTAssertTrue(makePanel().canBecomeKey)
  }

  func testKeyDownPassesKeyCodeToHandler() {
    let panel = makePanel()
    var received: [UInt16] = []
    panel.onKey = { received.append($0); return true }
    panel.keyDown(with: keyEvent(124))
    XCTAssertEqual(received, [124])
  }

  func testUnhandledKeysFallThroughWithoutCrashing() {
    let panel = makePanel()
    var called = false
    panel.onKey = { _ in called = true; return false }
    panel.keyDown(with: keyEvent(0))
    XCTAssertTrue(called)
  }

  func testNoHandlerFallsThroughWithoutCrashing() {
    makePanel().keyDown(with: keyEvent(0))
  }
}

// MARK: - MainFlutterWindow

final class MainFlutterWindowTests: XCTestCase {
  private var window: MainFlutterWindow {
    NSApp.windows.compactMap { $0 as? MainFlutterWindow }.first!
  }

  override func tearDown() {
    window.overlay.hide()
    super.tearDown()
  }

  // Single instance

  func testNoOtherInstanceForAnUnknownBundleId() {
    XCTAssertFalse(MainFlutterWindow.otherInstanceRunning(
      bundleIdentifier: "com.auxislabs.does-not-exist", currentPid: getpid()))
  }

  func testNilBundleIdMeansNoOtherInstance() {
    XCTAssertFalse(MainFlutterWindow.otherInstanceRunning(bundleIdentifier: nil, currentPid: getpid()))
  }

  func testTheCurrentProcessIsNotCountedAsAnotherInstance() {
    let running = NSRunningApplication.runningApplications(
      withBundleIdentifier: Bundle.main.bundleIdentifier!)
    let othersExpected = running.contains { $0.processIdentifier != getpid() }
    XCTAssertEqual(
      MainFlutterWindow.otherInstanceRunning(
        bundleIdentifier: Bundle.main.bundleIdentifier, currentPid: getpid()),
      othersExpected)
  }

  func testThisProcessCountsAsAnotherInstanceFromADifferentPid() {
    XCTAssertTrue(MainFlutterWindow.otherInstanceRunning(
      bundleIdentifier: Bundle.main.bundleIdentifier, currentPid: -1))
  }

  func testShowWindowNotificationNameIsStable() {
    XCTAssertEqual(MainFlutterWindow.showWindowNotification.rawValue,
                   "com.auxislabs.waterBreakReminder.showWindow")
  }

  func testShowWindowNotificationFromAnotherCopyShowsTheWindow() {
    window.orderOut(nil)
    let shown = expectation(for: NSPredicate { _, _ in self.window.isVisible }, evaluatedWith: nil)
    DistributedNotificationCenter.default().postNotificationName(
      MainFlutterWindow.showWindowNotification, object: nil, userInfo: nil, deliverImmediately: true)
    wait(for: [shown], timeout: 5)
  }

  // Login item

  private func freshDefaults() -> UserDefaults {
    let name = "RunnerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    addTeardownBlock { defaults.removePersistentDomain(forName: name) }
    return defaults
  }

  func testLoginItemRegistersOnceFromApplications() {
    let defaults = freshDefaults()
    var calls = 0
    MainFlutterWindow.registerLoginItemOnce(
      bundlePath: "/Applications/Water Break.app", defaults: defaults, register: { calls += 1 })
    XCTAssertEqual(calls, 1)
    XCTAssertTrue(defaults.bool(forKey: MainFlutterWindow.loginItemRegisteredKey))
    MainFlutterWindow.registerLoginItemOnce(
      bundlePath: "/Applications/Water Break.app", defaults: defaults, register: { calls += 1 })
    XCTAssertEqual(calls, 1, "second launch does not re-register")
  }

  func testLoginItemIsNotRegisteredForBuildCopies() {
    let defaults = freshDefaults()
    var calls = 0
    for path in ["/Users/me/project/build/Debug/Water Break.app", "/ApplicationsX/Water Break.app", ""] {
      MainFlutterWindow.registerLoginItemOnce(bundlePath: path, defaults: defaults, register: { calls += 1 })
    }
    XCTAssertEqual(calls, 0)
    XCTAssertFalse(defaults.bool(forKey: MainFlutterWindow.loginItemRegisteredKey))
  }

  func testFailedLoginItemRegistrationIsRetriedNextLaunch() {
    struct Failure: Error {}
    let defaults = freshDefaults()
    MainFlutterWindow.registerLoginItemOnce(
      bundlePath: "/Applications/Water Break.app", defaults: defaults, register: { throw Failure() })
    XCTAssertFalse(defaults.bool(forKey: MainFlutterWindow.loginItemRegisteredKey))
    var calls = 0
    MainFlutterWindow.registerLoginItemOnce(
      bundlePath: "/Applications/Water Break.app", defaults: defaults, register: { calls += 1 })
    XCTAssertEqual(calls, 1)
  }

  // Overlay channel

  private func call(_ method: String, _ args: Any? = nil) -> Any? {
    var reply: Any? = "no reply"
    window.handleOverlayCall(FlutterMethodCall(methodName: method, arguments: args)) { reply = $0 }
    return reply
  }

  func testShowCallOpensTheOverlayWithTheGivenText() {
    XCTAssertNil(call("show", ["title": "T", "message": "M", "snoozeLabel": "Snooze 5 min"]))
    XCTAssertEqual(window.overlay.panels.count, NSScreen.screens.count)
    XCTAssertEqual(window.overlay.buttonRows[0][.snooze]!.title, "Snooze 5 min")
  }

  func testShowCallWithoutArgumentsUsesDefaults() {
    XCTAssertNil(call("show"))
    XCTAssertEqual(window.overlay.buttonRows[0][.snooze]!.title, "Snooze")
  }

  func testHideCallClosesTheOverlay() {
    _ = call("show")
    XCTAssertNil(call("hide"))
    XCTAssertTrue(window.overlay.panels.isEmpty)
  }

  func testUnknownCallIsNotImplemented() {
    XCTAssertTrue((call("bogus") as AnyObject) === (FlutterMethodNotImplemented as AnyObject))
  }

  // Window and menu bar

  func testWindowHasTheExpectedSize() {
    XCTAssertEqual(window.contentLayoutRect.size, NSSize(width: 420, height: 620))
  }

  func testCloseOnlyHidesTheWindow() {
    window.showMainWindow()
    window.close()
    XCTAssertFalse(window.isVisible)
    XCTAssertTrue(NSApp.windows.contains(window), "window still exists")
  }

  func testShowMainWindowMakesItVisible() {
    window.orderOut(nil)
    window.showMainWindow()
    XCTAssertTrue(window.isVisible)
  }

  func testOpenFromMenuShowsTheWindow() {
    window.orderOut(nil)
    window.openFromMenu()
    XCTAssertTrue(window.isVisible)
  }

  func testStatusItemHasTheDropIconAndMenu() throws {
    let item = try XCTUnwrap(window.statusItem)
    XCTAssertNotNil(item.button?.image)
    let menu = try XCTUnwrap(item.menu)
    XCTAssertEqual(menu.items.count, 4)
    XCTAssertEqual(menu.items[0].title, "Open Water Break")
    XCTAssertTrue(menu.items[0].target === window)
    XCTAssertEqual(menu.items[0].action, #selector(MainFlutterWindow.openFromMenu))
    XCTAssertEqual(menu.items[1].title, "How it works")
    XCTAssertTrue(menu.items[1].target === window)
    XCTAssertEqual(menu.items[1].action, #selector(MainFlutterWindow.showHowItWorks))
    XCTAssertTrue(menu.items[2].isSeparatorItem)
    XCTAssertEqual(menu.items[3].title, "Quit")
    XCTAssertEqual(menu.items[3].keyEquivalent, "q")
    XCTAssertEqual(menu.items[3].action, #selector(NSApplication.terminate(_:)))
  }

  func testHowItWorksShowsTheWindow() {
    window.orderOut(nil)
    window.showHowItWorks()
    XCTAssertTrue(window.isVisible)
    XCTAssertNotNil(window.macChannel)
  }

  // macOS channel

  private func macCall(_ method: String) -> Any? {
    var reply: Any? = "no reply"
    window.handleMacCall(FlutterMethodCall(methodName: method, arguments: nil)) { reply = $0 }
    return reply
  }

  func testOpenNotificationSettingsOpensThisAppsPane() {
    var opened: [URL] = []
    let original = window.openURL
    window.openURL = { opened.append($0) }
    defer { window.openURL = original }

    XCTAssertNil(macCall("openNotificationSettings"))
    XCTAssertEqual(opened, [
      MainFlutterWindow.notificationSettingsURL(bundleIdentifier: Bundle.main.bundleIdentifier!),
    ])
  }

  func testNotificationSettingsURLTargetsTheBundle() {
    XCTAssertEqual(
      MainFlutterWindow.notificationSettingsURL(bundleIdentifier: "com.auxislabs.waterBreakReminder")
        .absoluteString,
      "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=com.auxislabs.waterBreakReminder")
  }

  // Dock

  /// Swaps in throwaway defaults so tests never change the installed app's
  /// setting, and restores the Dock policy afterwards.
  private func isolateDock() {
    let originalDefaults = window.defaults
    let originalPolicy = NSApp.activationPolicy()
    window.defaults = freshDefaults()
    addTeardownBlock { [window] in
      window.defaults = originalDefaults
      NSApp.setActivationPolicy(originalPolicy)
    }
  }

  func testShowsInTheDockByDefault() {
    isolateDock()
    XCTAssertTrue(window.showInDock)
    window.applyDockPolicy()
    XCTAssertEqual(NSApp.activationPolicy(), .regular)
  }

  func testHidingFromTheDockIsSavedAndApplied() {
    isolateDock()
    window.showInDock = false
    XCTAssertEqual(window.defaults.object(forKey: MainFlutterWindow.showInDockKey) as? Bool, false)
    XCTAssertEqual(NSApp.activationPolicy(), .accessory)
    window.showInDock = true
    XCTAssertEqual(NSApp.activationPolicy(), .regular)
  }

  func testDockSettingOverTheChannel() {
    isolateDock()
    XCTAssertEqual(macCall("getShowInDock") as? Bool, true)
    var reply: Any? = "no reply"
    window.handleMacCall(FlutterMethodCall(methodName: "setShowInDock", arguments: false)) { reply = $0 }
    XCTAssertNil(reply)
    XCTAssertEqual(macCall("getShowInDock") as? Bool, false)
    XCTAssertEqual(NSApp.activationPolicy(), .accessory)

    let shown = expectation(for: NSPredicate { _, _ in self.window.isVisible }, evaluatedWith: nil)
    wait(for: [shown], timeout: 5)
  }

  func testSetShowInDockWithoutABoolIsAnError() {
    isolateDock()
    var reply: Any?
    window.handleMacCall(FlutterMethodCall(methodName: "setShowInDock", arguments: "yes")) { reply = $0 }
    XCTAssertEqual((reply as? FlutterError)?.code, "bad_args")
    XCTAssertTrue(window.showInDock, "unchanged")
  }

  func testReopenShowsTheWindow() {
    window.orderOut(nil)
    window.handleReopen()
    XCTAssertTrue(window.isVisible)
  }

  func testUnknownMacCallIsNotImplemented() {
    XCTAssertTrue((macCall("bogus") as AnyObject) === (FlutterMethodNotImplemented as AnyObject))
  }

  func testOverlayActionsAreWired() {
    XCTAssertNotNil(window.overlay.onAction)
  }
}

// MARK: - AppDelegate

final class AppDelegateTests: XCTestCase {
  private var delegate: AppDelegate { NSApp.delegate as! AppDelegate }

  func testAppKeepsRunningWhenTheWindowCloses() {
    XCTAssertFalse(delegate.applicationShouldTerminateAfterLastWindowClosed(NSApp))
  }

  func testReopenShowsTheWindow() {
    let window = NSApp.windows.compactMap { $0 as? MainFlutterWindow }.first!
    window.orderOut(nil)
    XCTAssertTrue(delegate.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
    XCTAssertTrue(window.isVisible)
  }

  func testSupportsSecureRestorableState() {
    XCTAssertTrue(delegate.applicationSupportsSecureRestorableState(NSApp))
  }

  func testRunsAsMenuBarAppWithoutDockIcon() {
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "LSUIElement") as? Bool, true)
  }
}
