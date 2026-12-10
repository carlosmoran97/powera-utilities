import AppKit
import IOKit.hidsystem
import ServiceManagement
import SwiftUI

@main
@MainActor
final class PowerAUtilities: NSObject, NSApplicationDelegate {
    private let monitor = PowerAControllerMonitor()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let panelModel = PowerAPanelModel()
    private let idleIcon = PowerAUtilities.menuIcon(named: "PowerAMenuIdle", fallback: "gamecontroller")
    private let fixedIcon = PowerAUtilities.menuIcon(named: "PowerAMenuFixed", fallback: "gamecontroller.fill")

    static func main() {
        let application = NSApplication.shared
        let delegate = PowerAUtilities()
        application.setActivationPolicy(.accessory)
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = PowerAPanel(
            model: panelModel,
            onAction: { [weak self] in self?.performPanelAction() },
            onRetry: { [weak self] in self?.monitor.applyLight() },
            onQuit: { NSApp.terminate(nil) }
        )
        let hosting = NSHostingController(rootView: panel)
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
        popover.contentSize = hosting.sizeThatFits(in: NSSize(width: PowerAPanel.width, height: .greatestFiniteMagnitude))
        popover.behavior = .transient

        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        statusItem.button?.setAccessibilityLabel("PowerA Utilities")

        monitor.onChange = { [weak self] in self?.refreshPanel() }
        refreshPanel()
        monitor.start()
        removePreviousLoginItem()
        DispatchQueue.main.async { [weak self] in self?.showPanel() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showPanel()
        return false
    }

    @objc private func togglePanel() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        guard !popover.isShown, let button = statusItem.button, button.window != nil else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func refreshPanel() {
        let states = monitor.states
        let state = PowerAPanelState(states: states)
        if panelModel.state != state {
            panelModel.state = state
        }
        statusItem.button?.image = states.contains(.fixed) ? fixedIcon : idleIcon
        statusItem.button?.toolTip = "PowerA Utilities — \(state.status)"
    }

    private func performPanelAction() {
        switch panelModel.state {
        case .waiting:
            if let url = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
                NSWorkspace.shared.open(url)
            }
        case .permissionRequired:
            openInputPermissions()
        case .fixed, .unconfirmed:
            monitor.applyLight()
        case .applying:
            break
        }
    }

    private static func menuIcon(named name: String, fallback: String) -> NSImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "png")
        let customIcon = url.flatMap { NSImage(contentsOf: $0) }
        customIcon?.size = NSSize(width: 18, height: 18)
        let icon = customIcon ?? NSImage(systemSymbolName: fallback, accessibilityDescription: nil)
        icon?.isTemplate = true
        return icon
    }

    private func openInputPermissions() {
        if IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) {
            monitor.applyLight()
        } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    private func removePreviousLoginItem() {
        let defaults = UserDefaults.standard
        let migrationKey = "removedVersionOneLoginItem"
        guard !defaults.bool(forKey: migrationKey) else { return }

        let service = SMAppService.mainApp
        if service.status == .enabled || service.status == .requiresApproval {
            do {
                try service.unregister()
            } catch {
                powerALog.error("Removing the previous login item failed: \(error.localizedDescription, privacy: .public)")
                return
            }
        }
        defaults.set(true, forKey: migrationKey)
        powerALog.notice("Launch at login status after migration: \(service.status.rawValue, privacy: .public)")
    }
}
