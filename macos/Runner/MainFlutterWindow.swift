import Cocoa
import FlutterMacOS
import ServiceManagement

class MainFlutterWindow: NSWindow {
  let overlay = BreakOverlay()
  private(set) var statusItem: NSStatusItem?
  private(set) var macChannel: FlutterMethodChannel?
  var openURL: (URL) -> Void = { NSWorkspace.shared.open($0) }
  var defaults: UserDefaults = .standard
  private var activity: NSObjectProtocol?

  static let showInDockKey = "showInDock"

  /// Read natively at launch, before Dart runs, so the Dock icon appears
  /// (or not) straight away. Info.plist's LSUIElement keeps it hidden until then.
  var showInDock: Bool {
    get { defaults.object(forKey: Self.showInDockKey) as? Bool ?? true }
    set {
      defaults.set(newValue, forKey: Self.showInDockKey)
      applyDockPolicy()
    }
  }

  func applyDockPolicy() {
    NSApp.setActivationPolicy(showInDock ? .regular : .accessory)
  }

  static let showWindowNotification = Notification.Name("com.auxislabs.waterBreakReminder.showWindow")

  /// The XCTest host must not exit just because the installed app is running.
  private static var isRunningTests: Bool {
    ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
  }

  static func otherInstanceRunning(bundleIdentifier: String?, currentPid: pid_t) -> Bool {
    NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier ?? "")
      .contains { $0.processIdentifier != currentPid }
  }

  override func awakeFromNib() {
    // Every copy (installed, debug, release build) shares the same data, so a
    // second one would fire duplicate reminders. Hand off to the running one.
    if !Self.isRunningTests,
      Self.otherInstanceRunning(
        bundleIdentifier: Bundle.main.bundleIdentifier,
        currentPid: NSRunningApplication.current.processIdentifier)
    {
      DistributedNotificationCenter.default().postNotificationName(
        Self.showWindowNotification, object: nil, userInfo: nil, deliverImmediately: true)
      exit(0)
    }
    DistributedNotificationCenter.default().addObserver(
      forName: Self.showWindowNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.handleReopen() }

    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.setContentSize(NSSize(width: 420, height: 620))
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: "water_break/overlay",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleOverlayCall(call, result: result)
    }
    overlay.onAction = { action in
      channel.invokeMethod("overlayAction", arguments: action)
    }

    let macChannel = FlutterMethodChannel(
      name: "water_break/macos",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    macChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMacCall(call, result: result)
    }
    self.macChannel = macChannel

    setUpStatusItem()
    applyDockPolicy()
    if #available(macOS 13.0, *) {
      Self.registerLoginItemOnce(
        bundlePath: Bundle.main.bundlePath, defaults: .standard,
        register: { try SMAppService.mainApp.register() })
    }

    // Without this, App Nap can delay the Dart reminder timer by minutes
    // while the window is hidden.
    activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "Hourly break reminders")

    super.awakeFromNib()

    // Menu bar apps (LSUIElement) are not activated on launch.
    DispatchQueue.main.async { [weak self] in self?.showMainWindow() }
  }

  /// Closing the window only hides it so reminders keep running.
  override func close() {
    orderOut(nil)
  }

  func showMainWindow() {
    NSApp.activate(ignoringOtherApps: true)
    makeKeyAndOrderFront(nil)
  }

  /// Opened again from the Dock, Spotlight or Applications. Dart shows the
  /// instructions if setup isn't finished.
  func handleReopen() {
    showMainWindow()
    macChannel?.invokeMethod("reopened", arguments: nil)
  }

  func handleOverlayCall(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "show":
      let args = call.arguments as? [String: Any] ?? [:]
      overlay.show(
        title: args["title"] as? String ?? "Time for a break",
        message: args["message"] as? String ?? "",
        snoozeLabel: args["snoozeLabel"] as? String ?? "Snooze")
      result(nil)
    case "hide":
      overlay.hide()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func handleMacCall(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "openNotificationSettings":
      openURL(Self.notificationSettingsURL(bundleIdentifier: Bundle.main.bundleIdentifier ?? ""))
      result(nil)
    case "getShowInDock":
      result(showInDock)
    case "setShowInDock":
      guard let show = call.arguments as? Bool else {
        result(FlutterError(code: "bad_args", message: "Expected a Bool", details: nil))
        return
      }
      showInDock = show
      // Switching to accessory deactivates the app; keep the window up.
      DispatchQueue.main.async { [weak self] in self?.showMainWindow() }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  static func notificationSettingsURL(bundleIdentifier: String) -> URL {
    if #available(macOS 13.0, *) {
      return URL(
        string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(bundleIdentifier)")!
    }
    return URL(string: "x-apple.systempreferences:com.apple.preference.notifications")!
  }

  static let loginItemRegisteredKey = "loginItemRegistered"

  /// Only the installed copy registers, and only once, so turning it off in
  /// System Settings > General > Login Items sticks.
  static func registerLoginItemOnce(
    bundlePath: String, defaults: UserDefaults, register: () throws -> Void
  ) {
    guard bundlePath.hasPrefix("/Applications/"),
      !defaults.bool(forKey: loginItemRegisteredKey)
    else { return }
    do {
      try register()
      defaults.set(true, forKey: loginItemRegisteredKey)
    } catch {
      NSLog("Login item registration failed: \(error)")
    }
  }

  private func setUpStatusItem() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if let image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: "Water Break") {
      item.button?.image = image
    } else {
      item.button?.title = "Water"
    }

    let menu = NSMenu()
    let open = NSMenuItem(title: "Open Water Break", action: #selector(openFromMenu), keyEquivalent: "")
    open.target = self
    menu.addItem(open)
    let help = NSMenuItem(title: "How it works", action: #selector(showHowItWorks), keyEquivalent: "")
    help.target = self
    menu.addItem(help)
    menu.addItem(.separator())
    menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    item.menu = menu
    statusItem = item
  }

  @objc func openFromMenu() {
    showMainWindow()
  }

  @objc func showHowItWorks() {
    showMainWindow()
    macChannel?.invokeMethod("showWelcome", arguments: nil)
  }
}

/// Borderless panels refuse key status by default, which disables Return.
final class KeyablePanel: NSPanel {
  override var canBecomeKey: Bool { true }

  /// Returns true when the key code was handled.
  var onKey: ((UInt16) -> Bool)?

  override func keyDown(with event: NSEvent) {
    if onKey?(event.keyCode) != true { super.keyDown(with: event) }
  }
}

/// Dimmed, click-blocking panel on every display and every Space, including
/// over full-screen apps, with Skip, Snooze and Hydrated buttons.
final class BreakOverlay: NSObject {
  /// Left to right on the card. Raw values are the actions sent to Dart.
  enum Choice: String, CaseIterable {
    case skip, snooze, done
  }

  var onAction: ((String) -> Void)?

  private(set) var panels: [KeyablePanel] = []
  private var content: (title: String, message: String, snoozeLabel: String)?
  /// One row per panel, in [Choice.allCases] order.
  private(set) var buttonRows: [[Choice: NSButton]] = []
  private(set) var selected = Choice.done

  override init() {
    super.init()
    NotificationCenter.default.addObserver(
      self, selector: #selector(screensChanged),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
  }

  func show(title: String, message: String, snoozeLabel: String) {
    content = (title, message, snoozeLabel)
    selected = .done
    rebuild()
  }

  func hide() {
    content = nil
    panels.forEach { $0.orderOut(nil) }
    panels.removeAll()
    buttonRows.removeAll()
  }

  @objc private func screensChanged() {
    if content != nil { rebuild() }
  }

  private func rebuild() {
    panels.forEach { $0.orderOut(nil) }
    panels.removeAll()
    buttonRows.removeAll()
    guard let content = content else { return }

    for screen in NSScreen.screens {
      let panel = KeyablePanel(
        contentRect: screen.frame,
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: false)
      panel.level = .screenSaver
      panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
      panel.isOpaque = false
      panel.backgroundColor = NSColor.black.withAlphaComponent(0.55)
      panel.hidesOnDeactivate = false
      panel.isReleasedWhenClosed = false
      panel.contentView = makeCard(content)
      panel.onKey = { [weak self] keyCode in self?.handleKey(keyCode) ?? false }
      panel.setFrame(screen.frame, display: true)
      panel.orderFrontRegardless()
      if screen == NSScreen.main { panel.makeKey() }
      panels.append(panel)
    }
    updateHighlight()
  }

  func handleKey(_ keyCode: UInt16) -> Bool {
    let choices = Choice.allCases
    let index = choices.firstIndex(of: selected)!
    switch keyCode {
    case 123:  // Left arrow
      selected = choices[max(index - 1, 0)]
      updateHighlight()
    case 124:  // Right arrow
      selected = choices[min(index + 1, choices.count - 1)]
      updateHighlight()
    case 36, 76:  // Return, keypad Enter
      onAction?(selected.rawValue)
    default:
      return false
    }
    return true
  }

  /// Draws its own ring because the app stays inactive behind the overlay,
  /// so the system default-button styling would render grey.
  private func updateHighlight() {
    for row in buttonRows {
      for (choice, button) in row { style(button, selected: choice == selected) }
    }
  }

  private func style(_ button: NSButton, selected: Bool) {
    button.wantsLayer = true
    button.layer?.cornerRadius = 8
    button.layer?.borderWidth = selected ? 2.5 : 0
    button.layer?.borderColor = NSColor.controlAccentColor.cgColor
    button.bezelColor = selected ? .controlAccentColor : nil
  }

  private func makeCard(_ content: (title: String, message: String, snoozeLabel: String)) -> NSView {
    let root = NSView()

    let card = NSView()
    card.wantsLayer = true
    card.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    card.layer?.cornerRadius = 18
    card.translatesAutoresizingMaskIntoConstraints = false
    root.addSubview(card)

    let title = NSTextField(labelWithString: content.title)
    title.font = .systemFont(ofSize: 26, weight: .semibold)
    title.alignment = .center

    let message = NSTextField(wrappingLabelWithString: content.message)
    message.font = .systemFont(ofSize: 15)
    message.alignment = .center
    message.textColor = .secondaryLabelColor

    let titles: [Choice: String] = [.skip: "Skip", .snooze: content.snoozeLabel, .done: "Hydrated"]
    let actions: [Choice: Selector] = [
      .skip: #selector(skipPressed), .snooze: #selector(snoozePressed), .done: #selector(donePressed),
    ]
    var row: [Choice: NSButton] = [:]
    for choice in Choice.allCases {
      let button = NSButton(title: titles[choice]!, target: self, action: actions[choice]!)
      button.bezelStyle = .rounded
      button.controlSize = .large
      row[choice] = button
    }
    buttonRows.append(row)

    let buttons = NSStackView(views: Choice.allCases.map { row[$0]! })
    buttons.orientation = .horizontal
    buttons.spacing = 12

    var views: [NSView] = [title, message, buttons]
    if let image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: nil) {
      let icon = NSImageView(image: image)
      icon.symbolConfiguration = .init(pointSize: 44, weight: .regular)
      icon.contentTintColor = .systemBlue
      views.insert(icon, at: 0)
    }

    let stack = NSStackView(views: views)
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 14
    stack.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(stack)

    NSLayoutConstraint.activate([
      card.centerXAnchor.constraint(equalTo: root.centerXAnchor),
      card.centerYAnchor.constraint(equalTo: root.centerYAnchor),
      card.widthAnchor.constraint(equalToConstant: 380),
      stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 28),
      stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -24),
      stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 24),
      stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24),
      message.widthAnchor.constraint(lessThanOrEqualToConstant: 330),
    ])
    return root
  }

  @objc func donePressed() { onAction?(Choice.done.rawValue) }
  @objc func snoozePressed() { onAction?(Choice.snooze.rawValue) }
  @objc func skipPressed() { onAction?(Choice.skip.rawValue) }
}
