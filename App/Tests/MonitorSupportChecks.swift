import Foundation

@main
struct MonitorSupportChecks {
    static func main() throws {
        try checkModes()
        let supported = DisplayIdentity(vendor: 0x4C2D, model: 0x71F7, isBuiltin: false)
        precondition(MonitorSupport.availability(displays: []) == .notConnected)
        precondition(MonitorSupport.availability(displays: [supported]) == .available)
        precondition(MonitorSupport.availability(displays: [supported, supported]) == .ambiguous)
        for display in [DisplayIdentity(vendor: 0x4C2D, model: 1, isBuiltin: false),
                        DisplayIdentity(vendor: 1, model: 0x71F7, isBuiltin: false),
                        DisplayIdentity(vendor: 0x4C2D, model: 0x71F7, isBuiltin: true)] {
            precondition(MonitorSupport.availability(displays: [display]) == .notConnected)
        }

        let target = DDCMonitor(manufacturer: "SAM", name: "S27B80P", hasExternalService: true)
        let wrongSamsung = DDCMonitor(manufacturer: "SAM", name: "Other Samsung", hasExternalService: true)
        let wrongVendor = DDCMonitor(manufacturer: "DEL", name: "S27B80P", hasExternalService: true)
        let noService = DDCMonitor(manufacturer: "SAM", name: "S27B80P", hasExternalService: false)
        let values: [UInt16] = [0x0A01, 0x2A05, 0x2A06, 0x2A05, 0x2A04, 0x2A05]
        for monitors in [[], [wrongSamsung], [wrongVendor], [noService], [target, target], [target, noService]] {
            var writes = 0
            do {
                try DDCSequence.send(values, monitors: monitors, write: { _, _ in writes += 1; return true }, pause: { _ in })
                preconditionFailure("Unsupported or ambiguous monitors must be rejected")
            } catch {
                precondition(writes == 0, "Rejected configurations must never receive a DDC write")
            }
        }
        // An earlier UI check cannot authorize a later sequence after unplugging.
        precondition(MonitorSupport.availability(displays: [supported]).isAvailable)
        var writesAfterUnplug = 0
        do {
            try DDCSequence.send(values, monitors: [], write: { _, _ in writesAfterUnplug += 1; return true }, pause: { _ in })
            preconditionFailure("Disconnected monitor must fail final validation")
        } catch { precondition(writesAfterUnplug == 0) }

        var written: [UInt16] = []
        var pauses: [UInt32] = []
        try DDCSequence.send(values, monitors: [wrongVendor, target], write: { index, value in
            precondition(index == 1, "Only the selected monitor may receive writes")
            written.append(value)
            return true
        }, pause: { pauses.append($0) })
        precondition(written == values && pauses == Array(repeating: 300_000, count: 5))
        // Serial numbers are intentionally absent from the model-based selector.
        let selected = try MonitorSupport.selectDDC([target])
        precondition(selected == 0)
        var attempts = 0
        do {
            try DDCSequence.send(values, monitors: [target], write: { index, _ in
                precondition(index == 0)
                attempts += 1
                return attempts < 3
            }, pause: { _ in })
            preconditionFailure("A failed write must stop the sequence")
        } catch { precondition(attempts == 3, "Never retry or redirect after disconnect") }
        print("Monitor checks passed: model selection, ambiguity, no writes on rejection, disconnect and timing")
    }

    static func checkModes() throws {
        let off: [UInt8] = [0x6E, 0x88, 2, 0, 0x0A, 1, 0, 2, 0, 0, 0xBD]
        let unsupported: [UInt8] = [0x6E, 0x88, 2, 1, 0x0A, 1, 0xFF, 0xFF, 0, 0, 0xBE]
        let legacy = try DDCSequence.decodeMode(unsupported)
        precondition(legacy == nil)
        var replies: [[UInt8]?] = [nil, [0], off]
        var delays: [UInt32] = []
        let recovered = try DDCSequence.readMode(reply: { replies.removeFirst() }, pause: { delays.append($0) })
        precondition(recovered == .off && delays == [50_000, 50_000])
        var reads = 0
        do {
            _ = try DDCSequence.mode(for: "next", read: {
                try DDCSequence.readMode(reply: { reads += 1; return [0] }, pause: { _ in })
            }, write: { _ in preconditionFailure() }, pause: { _ in preconditionFailure() })
            preconditionFailure("Bad reads must never trigger the joystick")
        } catch { precondition(reads == 3) }
        for mode in EyeSaverMode.allCases {
            var reply = off
            reply[9] = UInt8(mode.rawValue)
            reply[10] ^= reply[9]
            let decoded = try DDCSequence.decodeMode(reply)
            precondition(decoded == mode)
        }
        var invalid = [Array(off.dropLast()), off + [0]]
        for index in off.indices {
            var reply = off
            reply[index] ^= 4
            if index != 10 { reply[10] ^= 4 }
            invalid.append(reply)
        }
        for reply in invalid {
            do {
                _ = try DDCSequence.decodeMode(reply)
                preconditionFailure("Invalid replies must never select a mode or the joystick")
            } catch {}
        }

        for current in EyeSaverMode.allCases {
            for command in ["--status", "next", "off", "low", "high"] {
                var actual = current
                var writes = 0, reads = 0
                var pauses: [UInt32] = []
                let result = try DDCSequence.mode(for: command, read: { reads += 1; return actual },
                    write: { value in
                        writes += 1
                        actual = EyeSaverMode(rawValue: Int(value))!
                        return true
                    }, pause: { pauses.append($0) })
                let next: [EyeSaverMode] = [.low, .high, .off]
                let target = command == "next" ? next[current.rawValue] : EyeSaverMode(argument: command) ?? current
                precondition(result == target && actual == target)
                precondition(writes == (target == current ? 0 : 1) && reads == writes + 1)
                precondition(pauses == (writes == 1 ? [500_000] : []))
            }
        }
        for command in ["--status", "next", "off", "low", "high"] {
            do {
                let result = try DDCSequence.mode(for: command, read: { nil },
                    write: { _ in preconditionFailure() }, pause: { _ in preconditionFailure() })
                precondition(result == nil && (command == "--status" || command == "next"))
            } catch { precondition(EyeSaverMode(argument: command) != nil) }
        }
        for accepted in [false, true] {
            var attempts = 0
            do {
                _ = try DDCSequence.mode(for: "low", read: { .off },
                    write: { _ in attempts += 1; return accepted }, pause: { _ in precondition(accepted) })
                preconditionFailure("Unconfirmed changes must fail")
            } catch { precondition(attempts == 1) }
        }
        print("Mode checks passed: reply validation, legacy detection, direct transitions and confirmation")
    }
}
