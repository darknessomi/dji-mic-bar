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

    private var offlineSince: TimeInterval?
    private var attempted = false
    private var request: (from: String, to: String, restoreTo: String?, deadline: TimeInterval)?
    private var temporary: (receiver: String, backup: String)?

    mutating func update(micAvailable: Bool?, audio: InputSnapshot, now: TimeInterval) -> Action {
        if micAvailable != false {
            offlineSince = nil
            attempted = false
        } else if offlineSince == nil {
            offlineSince = now
        }

        // Setting the default is asynchronous. Only take ownership of a confirmed switch.
        if let request {
            if audio.currentUID == request.from, now < request.deadline {
                return .wait(request.deadline - now)
            }
            self.request = nil
            if audio.currentUID == request.from { return .failed }
            if audio.currentUID == request.to, let receiver = request.restoreTo {
                temporary = (receiver, request.to)
            }
        }

        if let temporary {
            if let backup = audio.current, backup.uid == temporary.backup, audio.receiver?.uid == temporary.receiver {
                if micAvailable == true {
                    self.temporary = nil
                    request = (temporary.backup, temporary.receiver, nil, now + 2)
                    return .select(temporary.receiver)
                }
                // The lid closed while we were temporarily using the MacBook mic.
                if micAvailable == false, backup.kind == .builtIn, audio.lidClosed {
                    guard let replacement = audio.backup else { return .noBackup }
                    request = (temporary.backup, replacement.uid, temporary.receiver, now + 2)
                    return .select(replacement.uid)
                }
                return .usingBackup(backup.name)
            }
            // A different default or receiver invalidates our right to switch back.
            self.temporary = nil
        }

        guard let current = audio.current else { return .idle }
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
        request = (current.uid, backup.uid, current.uid, now + 2)
        return .select(backup.uid)
    }

    mutating func cancelRequest() {
        request = nil
    }
}
