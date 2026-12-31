import Combine
import CoreAudio
import Foundation
import IOKit.pwr_mgt
import OSLog

enum SystemInputs {
    static func snapshot() throws -> InputSnapshot {
        let system = AudioHardwareSystem.shared
        let inputs = try system.devices.compactMap { device -> AudioInput? in
            guard (try? device.isAlive) == true, (try? device.canBeDefaultInputDevice) == true,
                  let uid = try? device.uid, let transport = try? device.transportType else { return nil }
            let kind: AudioInput.Kind
            switch transport {
            case kAudioDeviceTransportTypeBuiltIn:
                kind = .builtIn
            case kAudioDeviceTransportTypeUSB:
                // The receiver is named "Wireless Mic Rx" on macOS. The USB model UID
                // includes the vendor and product IDs matched by MicReader.
                guard let model = try? device.modelUID.uppercased() else { return nil }
                let receiver = [":2CA3:4011", ":2CA3:4015", ":2CA3:4115"].contains { model.hasSuffix($0) }
                kind = receiver ? .receiver : .external
            case kAudioDeviceTransportTypeThunderbolt, kAudioDeviceTransportTypeDisplayPort,
                 kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE,
                 kAudioDeviceTransportTypePCI, kAudioDeviceTransportTypeFireWire:
                kind = .external
            default:
                kind = .other
            }
            return AudioInput(uid: uid, name: (try? device.name) ?? "", kind: kind)
        }
        return try InputSnapshot(currentUID: system.defaultInputDevice?.uid, inputs: inputs, lidClosed: lidClosed)
    }

    static var lidClosed: Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(service, kAppleClamshellStateKey as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Bool == true
    }

    static func select(_ uid: String, replacing currentUID: String?) throws -> Bool {
        let system = AudioHardwareSystem.shared
        guard let device = try system.device(forUID: uid), try device.isAlive, try device.canBeDefaultInputDevice,
              try system.defaultInputDevice?.uid == currentUID else { return false }
        try system.setDefaultInputDevice(device)
        return true
    }
}

@MainActor
final class InputSwitcher: ObservableObject {
    private static let enabledKey = "autoSwitchSystemInput"
    private static let properties = [kAudioHardwarePropertyDefaultInputDevice, kAudioHardwarePropertyDevices]
    private let log = Logger(subsystem: "local.djimicbar", category: "SystemInput")

    @Published var isEnabled = UserDefaults.standard.bool(forKey: enabledKey) {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
            if isEnabled { start() } else { stop() }
        }
    }
    @Published private(set) var status: String?
    private var micAvailable: Bool?
    private var routing = InputRouting()
    private var listener: AudioObjectPropertyListenerBlock?
    private var timer: Timer?
    private var lastLidClosed: Bool?
    private var readFailures = 0

    func start() {
        guard isEnabled, listener == nil else { return }
        readFailures = 0
        routing = InputRouting()
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        self.listener = listener
        for property in Self.properties {
            var address = PropertyAddress(property)
            guard AudioObjectAddPropertyListenerBlock(AudioHardwareSystem.shared.id, &address, .main, listener) == noErr else {
                stop()
                status = String(localized: "Couldn’t monitor the system input.")
                return
            }
        }
        log.notice("Monitoring default input")
        refresh()
    }

    func stop() {
        timer?.invalidate()
        lastLidClosed = nil
        status = nil
        if let listener {
            for property in Self.properties {
                var address = PropertyAddress(property)
                AudioObjectRemovePropertyListenerBlock(AudioHardwareSystem.shared.id, &address, .main, listener)
            }
            self.listener = nil
        }
    }

    func update(micAvailable: Bool?) {
        guard micAvailable != self.micAvailable else { return }
        self.micAvailable = micAvailable
        if listener != nil, let micAvailable {
            log.info("Usable transmitter: \(micAvailable)")
        }
        refresh()
    }

    /// Core Audio doesn't necessarily send a device notification when the lid moves.
    func checkLid() {
        if let lastLidClosed, SystemInputs.lidClosed != lastLidClosed { refresh() }
    }

    private func refresh() {
        guard listener != nil else { return }
        timer?.invalidate()
        let audio: InputSnapshot
        do {
            audio = try SystemInputs.snapshot()
            readFailures = 0
        } catch {
            // A transient HAL read error must not discard a pending switch or its confirmation.
            readFailures += 1
            if readFailures <= 3 { schedule(after: 0.5) }
            status = String(localized: "Couldn’t monitor the system input.")
            return
        }
        let action = routing.update(micAvailable: micAvailable, audio: audio, now: ProcessInfo.processInfo.systemUptime)
        lastLidClosed = nil
        var message = audio.current.map { String(localized: "Current input · \($0.name)") }
        switch action {
        case .idle: break
        case .wait(let seconds): schedule(after: seconds)
        case .select(let uid):
            do {
                guard try SystemInputs.select(uid, replacing: audio.currentUID) else {
                    routing.cancelRequest()
                    status = String(localized: "Couldn’t switch the system input.")
                    return
                }
                // Recheck even if Core Audio coalesces notifications.
                schedule(after: 0.25)
            } catch {
                routing.cancelRequest()
                log.error("Failed to change default input: \(error.localizedDescription)")
                message = String(localized: "Couldn’t switch the system input.")
            }
        case .usingBackup:
            if audio.current?.kind == .builtIn {
                lastLidClosed = audio.lidClosed
            }
        case .noBackup:
            lastLidClosed = audio.lidClosed
            message = String(localized: "No backup microphone available.")
        case .failed:
            message = String(localized: "Couldn’t switch the system input.")
        }
        if status != message { status = message }
    }

    private func schedule(after seconds: TimeInterval) {
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }
}
