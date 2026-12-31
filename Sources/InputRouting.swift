import Foundation

struct AudioInput {
    enum Kind { case receiver, builtIn, external, other }
    let uid: String
    let name: String
    let kind: Kind
}

struct InputSnapshot {
    let currentUID: String?
    let inputs: [AudioInput]
    let lidClosed: Bool

    var current: AudioInput? { inputs.first { $0.uid == currentUID } }

    /// The USB reader owns one receiver. Don't guess which one if several are attached.
    var receiver: AudioInput? {
        let receivers = inputs.filter { $0.kind == .receiver }
        return receivers.count == 1 ? receivers.first : nil
    }

    var backup: AudioInput? {
        // Core Audio still lists the built-in mic when the lid's hardware switch cuts it off.
        if !lidClosed, let builtIn = inputs.first(where: { $0.kind == .builtIn }) { return builtIn }
        return inputs.first { $0.kind == .external }
    }
}

/// Driven by receiver reports, Core Audio notifications and one-shot deadlines.
struct InputRouting {
    enum Action: Equatable {
        case idle, wait(TimeInterval), select(String), usingBackup(String), noBackup, failed
    }

    private enum PowerOn {
        case idle, offline, waitingForReceiver(until: TimeInterval)
    }

    private var offlineSince: TimeInterval?
    private var attempted = false
    private var powerOn = PowerOn.idle
    private var request: (from: String?, to: String, deadline: TimeInterval)?
    private var backupUID: String?

    mutating func update(micAvailable: Bool?, audio: InputSnapshot, now: TimeInterval) -> Action {
        if micAvailable != false {
            offlineSince = nil
            attempted = false
        } else if offlineSince == nil {
            offlineSince = now
            powerOn = .offline
        }

        // Setting the default is asynchronous. Only take ownership of a confirmed switch.
        if let request {
            if audio.currentUID == request.from, now < request.deadline {
                return .wait(request.deadline - now)
            }
            self.request = nil
            if audio.currentUID == request.from { return .failed }
            if let current = audio.current, current.uid == request.to, current.kind != .receiver {
                backupUID = current.uid
            }
        }

        // A confirmed power-on wins once, regardless of what was selected while offline.
        // Startup and later changes of the default input aren't power-on events.
        if micAvailable == true, case .offline = powerOn {
            backupUID = nil
            powerOn = .waitingForReceiver(until: now + 2)
        }
        if micAvailable == true, case .waitingForReceiver(let deadline) = powerOn {
            // The USB status report can precede the Core Audio device notification.
            if now < deadline, !audio.inputs.contains(where: { $0.kind == .receiver }) {
                return .wait(deadline - now)
            }
            powerOn = .idle
            guard now <= deadline, let receiver = audio.receiver, receiver.uid != audio.currentUID else { return .idle }
            request = (audio.currentUID, receiver.uid, now + 2)
            return .select(receiver.uid)
        }

        if audio.currentUID != backupUID { backupUID = nil }
        guard let current = audio.current else { return .idle }
        if current.uid == backupUID {
            // The lid closed while we were temporarily using the MacBook mic.
            if micAvailable == false, current.kind == .builtIn, audio.lidClosed {
                guard let replacement = audio.backup else { return .noBackup }
                request = (current.uid, replacement.uid, now + 2)
                return .select(replacement.uid)
            }
            return .usingBackup(current.name)
        }
        if current.kind != .receiver {
            // Don't override a manual selection of DJI later in this offline period.
            if micAvailable == false { attempted = true }
            return .idle
        }
        guard let offlineSince, !attempted, audio.receiver?.uid == current.uid else { return .idle }
        let remaining = offlineSince + 2 - now
        guard remaining <= 0 else { return .wait(remaining) }
        guard let backup = audio.backup else { return .noBackup }
        attempted = true
        request = (current.uid, backup.uid, now + 2)
        return .select(backup.uid)
    }

    mutating func cancelRequest() {
        request = nil
    }
}
