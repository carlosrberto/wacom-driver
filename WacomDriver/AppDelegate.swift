import AppKit
import SwiftUI

/// Menu bar item, settings window and About window. The app has no Dock icon.
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static let appName = "Wacom Driver"

    /// Set by the HID callbacks in main.swift.
    var tabletConnected = false {
        didSet {
            TabletStatus.shared.connected = tabletConnected
            updateIcon()
        }
    }

    private var statusItem: NSStatusItem!
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let permissionItem = NSMenuItem(
        title: "Allow Accessibility Access…", action: #selector(openAccessibilitySettings), keyEquivalent: "")
    private var settingsWindow: NSWindow?
    private var aboutWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = TabletIcon.menuBarImage()
        statusItem.button?.setAccessibilityLabel(Self.appName)

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(statusLine)
        permissionItem.target = self
        menu.addItem(permissionItem)
        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(item("About \(Self.appName)", #selector(openAbout)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Quit \(Self.appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
        updateIcon()
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        statusLine.title = tabletConnected ? "Tablet connected" : "Tablet not connected"
        // Without this permission macOS silently drops the events the driver posts.
        permissionItem.isHidden = CGPreflightPostEventAccess()
    }

    private func updateIcon() {
        // Dimmed while the tablet is unplugged.
        statusItem?.button?.appearsDisabled = !tabletConnected
    }

    @objc private func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    @objc func openSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(title: "Settings", SettingsView(store: .shared, status: .shared))
        }
        show(settingsWindow)
    }

    @objc func openAbout() {
        if aboutWindow == nil {
            aboutWindow = makeWindow(title: "About \(Self.appName)", AboutView())
        }
        show(aboutWindow)
    }

    /// A fixed window exactly as large as its content, so every control is visible.
    private func makeWindow(title: String, _ content: some View) -> NSWindow {
        let hosting = NSHostingController(rootView: content)
        let window = NSWindow(contentViewController: hosting)
        window.title = title
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(hosting.view.fittingSize)
        return window
    }

    private func show(_ window: NSWindow?) {
        guard let window else { return }
        if !window.isVisible { centre(window) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Centres the window on the display the cursor is on.
    private func centre(_ window: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return window.center() }
        window.setFrameOrigin(NSPoint(
            x: (area.midX - window.frame.width / 2).rounded(),
            y: (area.midY - window.frame.height / 2).rounded()))
    }
}
