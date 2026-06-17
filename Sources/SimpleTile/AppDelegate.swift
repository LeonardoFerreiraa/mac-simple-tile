import AppKit
@preconcurrency import ApplicationServices
import Foundation
import SimpleTileCore
import UserNotifications

// MARK: - RealNotifier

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

// MARK: - AppDelegate

private let kBundleID = "br.com.leonardoferreira.mac-simple-tile"

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var openAccessibilityMenuItem: NSMenuItem?
    private var axPollTimer: Timer?

    var notifier = RealNotifier()
    var config: Config = .default
    var configPath: URL?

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
        bootstrapAccessibility()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "⬛"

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
        // Next task: register hotkey + event tap here
    }

    private func updateMenubarStatus(trusted: Bool) {
        statusMenuItem?.title = trusted ? "✓ Active" : "⚠ Needs Accessibility"
        openAccessibilityMenuItem?.isHidden = trusted
    }

    @objc private func openConfigFile() {
        guard let path = configPath else { return }
        NSWorkspace.shared.open(path)
    }

    @objc private func reloadConfigFile() {
        let (cfg, source) = loadConfig()
        config = cfg
        if case .defaultsFallback(let err, _) = source {
            notifier.notify(title: "Config reload failed", body: "\(err)")
        }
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
