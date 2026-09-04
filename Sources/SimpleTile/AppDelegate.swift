import AppKit
@preconcurrency import ApplicationServices
import CoreGraphics
import Foundation
import SimpleTileCore
import UserNotifications
import os

let log = Logger(subsystem: "br.com.leonardoferreira.mac-simple-tile", category: "app")

@MainActor
public final class RealNotifier: Notifier {
    private var authorized = false

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) {
            [weak self] granted, _ in
            Task { @MainActor [weak self] in
                self?.authorized = granted
            }
        }
    }

    public func beep() {
        NSSound.beep()
    }

    public func notify(title: String, body: String) {
        if authorized {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            let req = UNNotificationRequest(
                identifier: UUID().uuidString,
                content: content,
                trigger: nil
            )
            UNUserNotificationCenter.current().add(req)
        } else {
            let alert = NSAlert()
            alert.messageText = title
            alert.informativeText = body
            alert.runModal()
        }
    }
}

private let kBundleID = "br.com.leonardoferreira.mac-simple-tile"

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var openAccessibilityMenuItem: NSMenuItem?
    private var axPollTimer: Timer?

    private var stateMachine: ArmedStateMachine?
    private var eventTap: EventTapController?

    var notifier = RealNotifier()
    var config: Config = .default
    var configPath: URL?

    private var configWatcher: ConfigWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: kBundleID)
            .filter { $0 != NSRunningApplication.current }
        if !others.isEmpty {
            exit(0)
        }

        notifier.requestAuthorization()

        let (cfg, source) = loadConfig()
        config = cfg
        switch source {
        case .loaded(let url):
            configPath = url
        case .defaultsWritten(let url):
            configPath = url
        case .defaultsFallback(_, let url):
            configPath = url
            notifier.notify(
                title: "Config error",
                body: "Using built-in defaults. Check \(url.path)."
            )
        }

        setupStatusItem()
        startHotKeyAndWatchers()
        bootstrapAccessibility()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let menu = NSMenu()

        let status = NSMenuItem(title: "⚠ Needs Accessibility", action: nil, keyEquivalent: "")
        status.isEnabled = false
        statusMenuItem = status
        menu.addItem(status)

        menu.addItem(.separator())

        let openCfg = NSMenuItem(
            title: "Open Config",
            action: #selector(openConfigFile),
            keyEquivalent: ""
        )
        openCfg.target = self
        menu.addItem(openCfg)

        let reloadCfg = NSMenuItem(
            title: "Reload Config",
            action: #selector(reloadConfigFile),
            keyEquivalent: ""
        )
        reloadCfg.target = self
        menu.addItem(reloadCfg)

        let axItem = NSMenuItem(
            title: "Open Accessibility Settings…",
            action: #selector(openAccessibilitySettings),
            keyEquivalent: ""
        )
        axItem.target = self
        openAccessibilityMenuItem = axItem
        menu.addItem(axItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quit)

        item.menu = menu
        statusItem = item

        updateMenubarStatus(trusted: AXIsProcessTrusted())
    }

    private func bootstrapAccessibility() {
        let opts =
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(opts) {
            onTrusted()
        } else {
            updateMenubarStatus(trusted: false)
            axPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) {
                [weak self] _ in
                MainActor.assumeIsolated {
                    if AXIsProcessTrusted() {
                        self?.axPollTimer?.invalidate()
                        self?.axPollTimer = nil
                        self?.onTrusted()
                    }
                }
            }
        }
    }

    func onTrusted() {
        updateMenubarStatus(trusted: true)
    }

    private func startHotKeyAndWatchers() {
        log.error(
            "startHotKeyAndWatchers: arm chord keyCode=\(self.config.hotkey.arm.keyCode) modifiers=\(self.config.hotkey.arm.modifiers, format: .hex) trusted=\(AXIsProcessTrusted())"
        )
        registerArmHotKey(chord: config.hotkey.arm, notifier: notifier) { [weak self] in
            log.error("hotkey fired")
            self?.onArmHotKey()
        }

        if let path = configPath {
            let watcher = ConfigWatcher { [weak self] in self?.applyReload() }
            watcher.start(configPath: path)
            configWatcher = watcher
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.onScreenParametersChanged() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        configWatcher?.stop()
        configWatcher = nil
    }

    func applyReload() {
        let oldHotkey = config.hotkey
        let (cfg, source) = loadConfig()
        switch source {
        case .loaded:
            let newHotkey = cfg.hotkey
            config = cfg
            if newHotkey != oldHotkey {
                registerArmHotKey(chord: newHotkey.arm, notifier: notifier) { [weak self] in
                    self?.onArmHotKey()
                }
            }
            notifier.notify(title: "Config reloaded", body: "Settings applied.")
        case .defaultsWritten:
            config = cfg
        case .defaultsFallback(let err, _):
            notifier.notify(title: "Config reload failed", body: "\(err)")

        }
    }

    private func onArmHotKey() {

        guard AXIsProcessTrusted() else {
            updateMenubarStatus(trusted: false)
            notifier.notify(
                title: "Needs Accessibility",
                body:
                    "Enable mac-simple-tile in System Settings → Privacy & Security → Accessibility."
            )
            return
        }

        if let machine = stateMachine, machine.isArmed {

            machine.arm(target: TargetContext(screenIndex: 0))
            eventTap?.stop()
            eventTap = nil
            stateMachine = nil
            return
        }

        guard let win = focusedWindow(), let axFrame = windowFrame(win) else {
            notifier.beep()
            return
        }

        let provider = RealScreenProvider()
        let screenIdx = pickScreenIndex(forAXWindowRect: axFrame, provider: provider)
        let screenFrameAX = Geometry.axRect(
            fromCocoaRect: provider.allFrames[screenIdx],
            primaryHeight: provider.primaryHeight
        )
        if isWindowFullscreen(win, screenFrame: screenFrameAX) {
            notifier.beep()
            return
        }

        let mover = AXWindowMover(window: win)
        let hud = RealHUD(config: config.hud)
        let machine = ArmedStateMachine(
            config: config,
            mover: mover,
            screenProvider: provider,
            notifier: notifier,
            hud: hud
        )
        stateMachine = machine

        let tap = EventTapController()
        tap.start(cancelKeyCode: config.hotkey.cancel.keyCode) { [weak self] key in
            self?.onKeyInput(key)
        }
        eventTap = tap

        machine.arm(target: TargetContext(screenIndex: screenIdx))
    }

    private func onKeyInput(_ key: KeyInput) {
        guard let machine = stateMachine else { return }
        machine.handleKey(key)
        if !machine.isArmed {
            eventTap?.stop()
            eventTap = nil
            stateMachine = nil
        }
    }

    private func onScreenParametersChanged() {
        stateMachine?.screenParametersChanged()
        eventTap?.stop()
        eventTap = nil
        stateMachine = nil
    }

    private func updateMenubarStatus(trusted: Bool) {
        statusItem?.button?.title = trusted ? "⬛" : "⚠"
        statusItem?.button?.toolTip =
            trusted ? "mac-simple-tile — active" : "mac-simple-tile — needs Accessibility"
        statusMenuItem?.title = trusted ? "✓ Active" : "⚠ Needs Accessibility"
        openAccessibilityMenuItem?.isHidden = trusted
    }

    @objc private func openConfigFile() {
        guard let path = configPath else { return }
        NSWorkspace.shared.open(path)
    }

    @objc private func reloadConfigFile() {
        applyReload()
    }

    @objc private func openAccessibilitySettings() {
        guard
            let url = URL(
                string:
                    "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
            )
        else { return }
        NSWorkspace.shared.open(url)
    }
}
