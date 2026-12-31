// mkdir -p build && swiftc Sources/InputRouting.swift Tests/InputRoutingTests.swift -o build/input-routing-tests && build/input-routing-tests
@main
enum InputRoutingTests {
    static let dji = AudioInput(uid: "rx", name: "DJI Mic", kind: .receiver)
    static let mac = AudioInput(uid: "mac", name: "MacBook Mic", kind: .builtIn)
    static let wired = AudioInput(uid: "usb", name: "USB Mic", kind: .external)
    static let virtual = AudioInput(uid: "virtual", name: "Loopback", kind: .other)

    static func snapshot(_ current: AudioInput?, inputs: [AudioInput] = [dji, virtual, wired, mac],
                         closed: Bool = false) -> InputSnapshot {
        InputSnapshot(currentUID: current?.uid, inputs: inputs, lidClosed: closed)
    }

    static func testBackupOrder() {
        let audio = snapshot(dji)
        precondition(audio.backup?.uid == mac.uid)
        precondition(snapshot(dji, inputs: [dji]).backup == nil)
        precondition(snapshot(dji, inputs: [dji, mac]).backup?.uid == mac.uid)
        precondition(snapshot(dji, inputs: [dji, mac], closed: true).backup == nil)
        precondition(snapshot(dji, closed: true).backup?.uid == wired.uid)
        let unavailable = snapshot(dji, inputs: [dji, virtual])
        var route = InputRouting()
        precondition(route.update(micAvailable: false, audio: unavailable, now: 0) == .wait(2))
        precondition(route.update(micAvailable: false, audio: unavailable, now: 2) == .noBackup)
        precondition(route.update(micAvailable: false, audio: audio, now: 3) == .select(mac.uid))
    }

    static func testConditions() {
        var route = InputRouting()
        let other = AudioInput(uid: "rx2", name: dji.name, kind: .receiver)
        let multiple = snapshot(dji, inputs: [dji, other, mac])
        precondition(route.update(micAvailable: false, audio: multiple, now: 0) == .idle)
        precondition(route.update(micAvailable: false, audio: multiple, now: 3) == .idle)
        precondition(route.update(micAvailable: false, audio: snapshot(nil), now: 4) == .idle)
        precondition(route.update(micAvailable: false, audio: snapshot(wired), now: 5) == .idle)
        precondition(route.update(micAvailable: false, audio: snapshot(dji), now: 5.5) == .idle)
        precondition(route.update(micAvailable: true, audio: snapshot(wired), now: 6) == .select(dji.uid))

        let audio = snapshot(dji)
        precondition(route.update(micAvailable: nil, audio: audio, now: 7) == .idle)
        precondition(route.update(micAvailable: false, audio: audio, now: 8) == .wait(2))
        precondition(route.update(micAvailable: true, audio: audio, now: 9) == .idle)
        precondition(route.update(micAvailable: false, audio: audio, now: 10) == .wait(2))
        precondition(route.update(micAvailable: nil, audio: audio, now: 11) == .idle)
        precondition(route.update(micAvailable: false, audio: audio, now: 12) == .wait(2))
        precondition(route.update(micAvailable: false, audio: audio, now: 13.5) == .wait(0.5))
        precondition(route.update(micAvailable: false, audio: audio, now: 14) == .select(mac.uid))
    }

    static func pendingBackup() -> InputRouting {
        var route = InputRouting()
        precondition(route.update(micAvailable: false, audio: snapshot(dji), now: 0) == .wait(2))
        precondition(route.update(micAvailable: false, audio: snapshot(dji), now: 2) == .select(mac.uid))
        return route
    }

    static func testRestore() {
        var route = pendingBackup()
        precondition(route.update(micAvailable: false, audio: snapshot(dji), now: 3) == .wait(1))
        precondition(route.update(micAvailable: false, audio: snapshot(mac), now: 3.5) == .usingBackup(mac.name))
        precondition(route.update(micAvailable: nil, audio: snapshot(mac), now: 4) == .usingBackup(mac.name))
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 5) == .select(dji.uid))
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 6) == .wait(1))
        precondition(route.update(micAvailable: true, audio: snapshot(dji), now: 7) == .idle)

        // The mic may reconnect before Core Audio confirms the fallback.
        route = pendingBackup()
        precondition(route.update(micAvailable: true, audio: snapshot(dji), now: 3) == .wait(1))
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 3.5) == .select(dji.uid))
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 5.5) == .failed)
    }

    static func testPowerOnPrefersDJIOnce() {
        for input in [mac, wired, virtual, nil] {
            var route = InputRouting()
            // Launching with an already linked mic should not override an existing selection.
            precondition(route.update(micAvailable: true, audio: snapshot(input), now: 0) == .idle)
            precondition(route.update(micAvailable: false, audio: snapshot(input), now: 1) == .idle)
            // The receiver can report a link before it knows the charging state.
            precondition(route.update(micAvailable: nil, audio: snapshot(input), now: 2) == .idle)
            precondition(route.update(micAvailable: true, audio: snapshot(input), now: 3) == .select(dji.uid))
            precondition(route.update(micAvailable: true, audio: snapshot(dji), now: 4) == .idle)
            precondition(route.update(micAvailable: true, audio: snapshot(wired), now: 5) == .idle)
            precondition(route.update(micAvailable: nil, audio: snapshot(wired), now: 6) == .idle)
            precondition(route.update(micAvailable: true, audio: snapshot(wired), now: 7) == .idle)
            precondition(route.update(micAvailable: false, audio: snapshot(wired), now: 8) == .idle)
            precondition(route.update(micAvailable: true, audio: snapshot(wired), now: 9) == .select(dji.uid))
        }
    }

    static func testReceiverDiscoveryAtPowerOn() {
        let missing = snapshot(mac, inputs: [mac])
        let other = AudioInput(uid: "rx2", name: dji.name, kind: .receiver)
        let multiple = snapshot(mac, inputs: [mac, dji, other])
        var route = InputRouting()
        precondition(route.update(micAvailable: false, audio: missing, now: 0) == .idle)
        precondition(route.update(micAvailable: true, audio: missing, now: 1) == .wait(2))
        precondition(route.update(micAvailable: true, audio: missing, now: 2) == .wait(1))
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 2.5) == .select(dji.uid))

        // A late arrival or two receivers cannot trigger a surprise switch.
        route = InputRouting()
        precondition(route.update(micAvailable: false, audio: missing, now: 0) == .idle)
        precondition(route.update(micAvailable: true, audio: missing, now: 1) == .wait(2))
        precondition(route.update(micAvailable: true, audio: missing, now: 3) == .idle)
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 4) == .idle)
        precondition(route.update(micAvailable: false, audio: multiple, now: 5) == .idle)
        precondition(route.update(micAvailable: true, audio: multiple, now: 6) == .idle)
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 7) == .idle)
    }

    static func testPowerOnAfterFallback() {
        var route = pendingBackup()
        precondition(route.update(micAvailable: false, audio: snapshot(dji), now: 4) == .failed)
        precondition(route.update(micAvailable: false, audio: snapshot(dji), now: 5) == .idle)
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 6) == .select(dji.uid))

        route = pendingBackup()
        route.cancelRequest()
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 3) == .select(dji.uid))

        route = pendingBackup()
        precondition(route.update(micAvailable: false, audio: snapshot(mac), now: 3) == .usingBackup(mac.name))
        var restarted = InputRouting()
        precondition(restarted.update(micAvailable: true, audio: snapshot(mac), now: 4) == .idle)
        precondition(route.update(micAvailable: false, audio: snapshot(wired), now: 4) == .idle)
        precondition(route.update(micAvailable: true, audio: snapshot(wired), now: 5) == .select(dji.uid))
        precondition(route.update(micAvailable: true, audio: snapshot(dji), now: 6) == .idle)
        precondition(route.update(micAvailable: true, audio: snapshot(mac), now: 7) == .idle)
    }

    static func testLidChange() {
        var route = pendingBackup()
        precondition(route.update(micAvailable: false, audio: snapshot(mac), now: 3) == .usingBackup(mac.name))
        precondition(route.update(micAvailable: false, audio: snapshot(mac, closed: true), now: 4) == .select(wired.uid))
        precondition(route.update(micAvailable: false, audio: snapshot(wired, closed: true), now: 5) == .usingBackup(wired.name))
        precondition(route.update(micAvailable: true, audio: snapshot(wired), now: 6) == .select(dji.uid))
    }

    static func main() {
        testBackupOrder()
        testConditions()
        testRestore()
        testPowerOnPrefersDJIOnce()
        testReceiverDiscoveryAtPowerOn()
        testPowerOnAfterFallback()
        testLidChange()
    }
}
