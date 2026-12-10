import AppKit
import IOKit.hidsystem
import ServiceManagement

@main
@MainActor
final class PowerAUtilities: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let monitor = PowerAControllerMonitor()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let idleIcon = PowerAUtilities.menuIcon(named: "PowerAMenuIdle", fallback: "gamecontroller")
    private let fixedIcon = PowerAUtilities.menuIcon(named: "PowerAMenuFixed", fallback: "gamecontroller.fill")
    private let status = NSMenuItem(title: "Esperando el mando PowerA…", action: nil, keyEquivalent: "")
    private let apply = NSMenuItem(
        title: "Fijar luz del jugador 1", action: #selector(applyLight), keyEquivalent: ""
    )
    private let permissions = NSMenuItem(
        title: "Abrir permisos de entrada…", action: #selector(openInputPermissions), keyEquivalent: ""
    )

    static func main() {
        let application = NSApplication.shared
        let delegate = PowerAUtilities()
        application.setActivationPolicy(.accessory)
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        let name = NSMenuItem(title: "PowerA Utilities", action: nil, keyEquivalent: "")
        name.isEnabled = false
        status.isEnabled = false
        for item in [name, status, .separator(), apply, permissions, .separator()] {
            menu.addItem(item)
        }
        for item in [apply, permissions] { item.target = self }
        let quit = NSMenuItem(title: "Salir de PowerA Utilities", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        statusItem.menu = menu
        statusItem.button?.setAccessibilityLabel("PowerA Utilities")

        monitor.onChange = { [weak self] in self?.refreshMenu() }
        refreshMenu()
        monitor.start()
        removePreviousLoginItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenu()
    }

    private func refreshMenu() {
        let states = monitor.states
        let fixing = states.contains(.applying)
        if states.isEmpty {
            status.title = "Esperando el mando PowerA…"
        } else if fixing {
            status.title = "Fijando la luz del jugador 1…"
        } else if states.contains(.permissionRequired) {
            status.title = "Permiso de entrada necesario"
        } else if states.contains(.unconfirmed) {
            status.title = "El mando no confirmó la luz"
        } else {
            status.title = "Jugador 1 · Luz fija"
        }

        apply.isEnabled = !states.isEmpty && !fixing
        permissions.isHidden = !states.contains(.permissionRequired)
        statusItem.button?.image = states.contains(.fixed) ? fixedIcon : idleIcon
        statusItem.button?.toolTip = "PowerA Utilities — \(status.title)"
    }

    private static func menuIcon(named name: String, fallback: String) -> NSImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "png")
        let customIcon = url.flatMap { NSImage(contentsOf: $0) }
        customIcon?.size = NSSize(width: 18, height: 18)
        let icon = customIcon ?? NSImage(systemSymbolName: fallback, accessibilityDescription: nil)
        icon?.isTemplate = true
        return icon
    }

    @objc private func applyLight() {
        monitor.applyLight()
    }

    @objc private func openInputPermissions() {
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
