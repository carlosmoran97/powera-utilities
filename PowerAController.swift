import Foundation
import IOKit.hid
import os

let powerALog = Logger(subsystem: "com.carlosmoran.powera-utilities", category: "PowerA")

@MainActor
final class PowerAControllerMonitor {
    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
    private var connections: [IOHIDDevice: PowerAConnection] = [:]
    var onChange: (() -> Void)?

    var states: [PowerAConnection.State] {
        connections.values.map(\.state)
    }

    func start() {
        let matching: [String: Any] = [
            kIOHIDProductKey: "Lic Pro Controller",
            kIOHIDTransportKey: "Bluetooth",
            kIOHIDPrimaryUsagePageKey: 0x01,
            kIOHIDPrimaryUsageKey: 0x05,
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, result, _, device in
            guard let context, result == kIOReturnSuccess else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerAControllerMonitor>.fromOpaque(context)
                    .takeUnretainedValue().connected(device)
            }
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerAControllerMonitor>.fromOpaque(context)
                    .takeUnretainedValue().disconnected(device)
            }
        }, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)

        let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []
        for device in devices { connected(device) }
    }

    func stop() {
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        for connection in connections.values { connection.stop() }
        connections.removeAll()
    }

    func applyLight() {
        for connection in connections.values { connection.applyLight() }
    }

    private func connected(_ device: IOHIDDevice) {
        guard connections[device] == nil else { return }
        powerALog.notice("Bluetooth controller connected")
        let connection = PowerAConnection(device: device) { [weak self] in self?.onChange?() }
        connections[device] = connection
        connection.applyLight()
    }

    private func disconnected(_ device: IOHIDDevice) {
        guard let connection = connections.removeValue(forKey: device) else { return }
        connection.stop()
        powerALog.notice("Bluetooth controller disconnected")
        onChange?()
    }
}

@MainActor
final class PowerAConnection {
    enum State: Equatable {
        case applying
        case fixed
        case permissionRequired
        case unconfirmed
    }

    private let device: IOHIDDevice
    private let onChange: () -> Void
    private let inputBufferSize = 512
    private let inputBuffer: UnsafeMutablePointer<UInt8>
    private var isOpen = false
    private var attempt = 0
    private var packetNumber: UInt8 = 0
    private var retry: DispatchWorkItem?
    private var generation = 0
    private(set) var state = State.applying

    init(device: IOHIDDevice, onChange: @escaping () -> Void) {
        self.device = device
        self.onChange = onChange
        inputBuffer = .allocate(capacity: inputBufferSize)
    }

    deinit {
        inputBuffer.deallocate()
    }

    func applyLight() {
        stop()
        state = .applying
        onChange()
        attempt = 0
        scheduleAttempt(after: 0.2)
    }

    func stop() {
        generation += 1
        retry?.cancel()
        retry = nil
        if isOpen {
            IOHIDDeviceRegisterInputReportCallback(device, inputBuffer, inputBufferSize, nil, nil)
            IOHIDDeviceClose(device, 0)
            isOpen = false
        }
    }

    private func scheduleAttempt(after delay: TimeInterval) {
        let work = DispatchWorkItem { [weak self] in self?.sendLightCommand() }
        retry = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func sendLightCommand() {
        retry = nil
        guard attempt < 4 else {
            finish(.unconfirmed)
            powerALog.error("Player 1 LED was not acknowledged")
            return
        }
        attempt += 1

        if !isOpen {
            let result = IOHIDDeviceOpen(device, 0)
            switch result {
            case kIOReturnSuccess:
                isOpen = true
                listenForAcknowledgement()
            case kIOReturnNotPermitted, kIOReturnNotPrivileged:
                finish(.permissionRequired)
                powerALog.error("Access to the Bluetooth controller was denied: \(result, privacy: .public)")
                return
            default:
                powerALog.error("Opening the Bluetooth controller failed: \(result, privacy: .public)")
                scheduleAttempt(after: 0.8)
                return
            }
        }

        var report = [UInt8](repeating: 0, count: 49)
        // Output 0x01 includes neutral rumble data and a single player-light subcommand.
        report.replaceSubrange(0..<12, with: [
            0x01, packetNumber, 0x00, 0x01, 0x40, 0x40, 0x00, 0x01, 0x40, 0x40, 0x30, 0x01,
        ])
        packetNumber = (packetNumber + 1) & 0x0f
        let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x01, report, report.count)
        if result != kIOReturnSuccess {
            powerALog.error("Writing the player light failed: \(result, privacy: .public)")
        }
        scheduleAttempt(after: 0.8)
    }

    private func listenForAcknowledgement() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, inputBuffer, inputBufferSize, { context, result, _, _, id, bytes, count in
            guard let context, result == kIOReturnSuccess, id == 0x21, count > 0 else { return }
            let offset = bytes[0] == 0x21 ? 1 : 0
            guard count >= offset + 14,
                  bytes[offset + 12] & 0x80 != 0,
                  bytes[offset + 13] == 0x30 else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerAConnection>.fromOpaque(context).takeUnretainedValue().acknowledged()
            }
        }, context)
    }

    private func acknowledged() {
        let expectedGeneration = generation
        // Close the report listener after IOKit returns from its callback.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.generation == expectedGeneration, self.state == .applying else { return }
            self.finish(.fixed)
            powerALog.notice("Controller acknowledged the steady Player 1 LED")
        }
    }

    private func finish(_ state: State) {
        stop()
        self.state = state
        onChange()
    }
}
