// mkdir -p build && swiftc Sources/Protocol.swift Tests/ProtocolTests.swift -o build/protocol-tests && build/protocol-tests
@main
enum ProtocolTests {
    // apply() receives frames after PacketParser has already checked their CRCs.
    static func packet(_ data: [UInt8]) -> [UInt8] {
        [UInt8](repeating: 0, count: 9) + [0x5b, 0x03] + data + [0, 0]
    }

    static func identity(mic: String?) -> [UInt8] {
        let receiver = Array("DJI Mic Mini 2".utf8)
        var data = [UInt8](repeating: 0, count: 45)
        data[3] = 0x01
        data[44] = UInt8(receiver.count)
        data += receiver
        guard let mic else { return packet(data) }
        var tx = [UInt8](repeating: 0, count: 42)
        tx[0] = 1
        tx[1] = 1
        tx[41] = UInt8(mic.utf8.count)
        return packet(data + tx + mic.utf8)
    }

    static func testUsableTransmitter() {
        func status(_ masks: UInt8..., charging: UInt8 = 0) -> [UInt8] {
            var data = [UInt8](repeating: 0, count: 41)
            data[3] = 0x03
            for mask in masks {
                data[33] |= mask
                data += [0x02, mask] + [UInt8](repeating: 0, count: 30)
                if charging & mask != 0 { data[data.count - 32 + 7] = 0x02 }
            }
            return packet(data)
        }

        var state = MicState(link: .connected)
        let levels = packet([0, 0, 0, 5, 1, 0, 0, 0, 0, 42])
        precondition(state.hasUsableTransmitter == nil)
        apply(packet: levels, to: &state)
        precondition(state.hasUsableTransmitter == nil)
        apply(packet: identity(mic: "DJI Mic Mini"), to: &state)
        precondition(state.hasUsableTransmitter == nil)
        for frame in [status(1, 2), status(2)] {
            apply(packet: frame, to: &state, includeLevels: false)
            precondition(state.hasUsableTransmitter == true)
        }

        // Identity, partial records and unknown masks cannot prove a disconnect.
        apply(packet: identity(mic: nil), to: &state)
        precondition(state.hasUsableTransmitter == true)
        apply(packet: Array(status(1).dropLast()), to: &state)
        precondition(state.hasUsableTransmitter == true)
        apply(packet: status(0xff), to: &state)
        precondition(state.hasUsableTransmitter == true)
        apply(packet: status(), to: &state)
        precondition(state.hasUsableTransmitter == false)
        apply(packet: levels, to: &state)
        precondition(state.hasUsableTransmitter == false)
        apply(packet: Array(identity(mic: "DJI Mic Mini").dropLast()), to: &state)
        precondition(state.hasUsableTransmitter == false)
        apply(packet: status(8), to: &state)
        precondition(state.hasUsableTransmitter == true)
        apply(packet: status(1, 2, charging: 1), to: &state)
        precondition(state.hasUsableTransmitter == true)
        apply(packet: status(1, 2, charging: 3), to: &state)
        apply(packet: identity(mic: "DJI Mic Mini"), to: &state)
        precondition(state.hasUsableTransmitter == false)
        var pending = status()
        pending[44] = 2
        apply(packet: pending, to: &state)
        precondition(state.hasUsableTransmitter == nil)
        apply(packet: status(2, charging: 2), to: &state)
        precondition(state.hasUsableTransmitter == false)
        apply(packet: status(2), to: &state)
        precondition(state.hasUsableTransmitter == true)
    }

    static func testMicLEDs() {
        let on = SettingChange.micLed(true)
        let off = SettingChange.micLed(false)
        precondition(SettingChange(arg: "micLed=on") == on && SettingChange(arg: "led=off") == off)
        precondition(SettingChange(arg: "micLed=invalid") == nil)
        precondition(on.key == off.key && !on.isRxSetting)
        for (change, value) in [(on, UInt8(0)), (off, UInt8(2))] {
            let command = change.encoded!
            precondition(command.addr == 0xffff && command.cmd == 0x0a && command.val == value)
        }

        var state = MicState(link: .connected)
        precondition(!on.isReflected(in: state) && !off.isReflected(in: state))
        var status = [UInt8](repeating: 0, count: 41 + 32)
        status[3] = 0x03
        status[41] = 2
        status[42] = 2 // Only the second slot is linked.
        for (flags, current, opposite) in [(UInt8(0x10), on, off), (UInt8(0x12), off, on)] {
            status[41 + 6] = flags
            apply(packet: packet(status), to: &state, includeLevels: false)
            precondition(current.isReflected(in: state) && !opposite.isReflected(in: state))
            precondition(!current.shouldSend(in: state, pending: nil))
            precondition(opposite.shouldSend(in: state, pending: nil))
            precondition(!opposite.shouldSend(in: state, pending: opposite))
            precondition(current.shouldSend(in: state, pending: opposite))
        }
    }

    static func main() {
        testUsableTransmitter()
        testMicLEDs()
        var state = MicState(link: .connected)
        let levels = packet([0, 0, 0, 5, 1, 0, 0, 0, 0, 42])
        precondition(apply(packet: levels, to: &state, includeLevels: false).isEmpty)
        precondition(state.tx.isEmpty)

        var status = [UInt8](repeating: 0, count: 41 + 32)
        status[3] = 0x03
        status[41] = 2
        status[42] = 1
        status[48] = 4 << 2
        status[50] = 0x40
        apply(packet: packet(status), to: &state, includeLevels: false)
        precondition(state.tx[1]?.batteryLevel == 4 && state.tx[1]?.voiceToneRich == nil)
        precondition(state.tx[1]?.miniModel == nil)
        precondition(TxInfo(slot: 1, name: "DJI Mic Mini 2S").miniModel == nil)
        apply(packet: identity(mic: "DJI Mic Mini"), to: &state, includeLevels: false)
        precondition(state.displayName == "DJI Mic Mini" && state.rx?.name == "DJI Mic Mini 2")
        precondition(state.tx[1]?.miniModel == .mini)
        precondition(apply(packet: levels, to: &state) == [1: 42])

        apply(packet: identity(mic: "DJI Mic Mini 2"), to: &state)
        apply(packet: packet(status), to: &state)
        precondition(state.displayName == "DJI Mic Mini 2" && state.tx[1]?.voiceToneRich == true)
        precondition(state.tx[1]?.miniModel == .mini2)
        apply(packet: identity(mic: "DJI Mic Mini"), to: &state)
        precondition(state.tx[1]?.voiceToneRich == nil)
        state.tx[2] = TxInfo(slot: 2, name: "DJI Mic Mini")
        precondition(state.displayName == "DJI Mic Mini")
        state.tx[2]?.name = "DJI Mic Mini 2"
        precondition(state.displayName == "DJI Mic Mini + DJI Mic Mini 2")
        precondition(state.transmitters.map(\.miniModel) == [.mini, .mini2])
        state.tx[1]?.name = "DJI Mic Mini 2"
        state.tx[2]?.name = "DJI Mic Mini"
        precondition(state.transmitters.map(\.miniModel) == [.mini2, .mini])
        state.tx.removeAll()
        precondition(state.displayName == "Receiver · DJI Mic Mini 2")
    }
}
