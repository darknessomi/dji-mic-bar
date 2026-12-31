// mkdir -p build && swiftc Sources/Protocol.swift Tests/ProtocolTests.swift -o build/protocol-tests && build/protocol-tests
@main
enum ProtocolTests {
    // apply() receives frames after PacketParser has already checked their CRCs.
    static func packet(_ data: [UInt8]) -> [UInt8] {
        [UInt8](repeating: 0, count: 9) + [0x5b, 0x03] + data + [0, 0]
    }

    static func main() {
        var state = MicState(link: .connected)
        let levels = packet([0, 0, 0, 5, 1, 0, 0, 0, 0, 42])
        precondition(apply(packet: levels, to: &state, includeLevels: false).isEmpty)
        precondition(state.tx.isEmpty)

        var status = [UInt8](repeating: 0, count: 41 + 32)
        status[3] = 0x03
        status[41] = 2
        status[42] = 1
        status[48] = 4 << 2
        apply(packet: packet(status), to: &state, includeLevels: false)
        precondition(state.tx[1]?.batteryLevel == 4)
        precondition(apply(packet: levels, to: &state) == [1: 42])
    }
}
