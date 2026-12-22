import Foundation

enum DDCSequence {
    static func readMode(reply: () -> [UInt8]?, pause: (UInt32) -> Void) throws -> EyeSaverMode? {
        for attempt in 0..<3 {
            if attempt > 0 { pause(50_000) }
            guard let bytes = reply() else { continue }
            do {
                return try decodeMode(bytes)
            } catch where attempt < 2 {
                continue
            }
        }
        throw error("Unable to read Eye Saver. Check the monitor connection.")
    }

    // Only a valid unsupported reply permits the virtual joystick fallback.
    static func decodeMode(_ reply: [UInt8]) throws -> EyeSaverMode? {
        guard reply.count == 11, reply[0...2] == [0x6E, 0x88, 0x02], reply[4] == 0x0A,
              reply.dropLast().reduce(UInt8(0x50), ^) == reply[10] else {
            throw error("Invalid Eye Saver reply. Check the monitor connection.")
        }
        if reply[3] == 1 { return nil }
        let maximum = Int(reply[6]) << 8 | Int(reply[7])
        let current = Int(reply[8]) << 8 | Int(reply[9])
        guard reply[3] == 0, reply[5] == 1, maximum == 2, let mode = EyeSaverMode(rawValue: current) else {
            throw error("Unexpected Eye Saver mode data from the monitor.")
        }
        return mode
    }

    static func mode(for command: String, read: () throws -> EyeSaverMode?,
                     write: (UInt16) -> Bool, pause: (UInt32) -> Void) throws -> EyeSaverMode? {
        guard let current = try read() else {
            guard command == "--status" || command == "next" else {
                throw error("This monitor only supports Next mode.")
            }
            return nil
        }
        if command == "--status" { return current }
        let target: EyeSaverMode
        if command == "next" {
            target = EyeSaverMode(rawValue: current.rawValue + 1) ?? .off
        } else if let mode = EyeSaverMode(argument: command) {
            target = mode
        } else {
            throw error("Unknown Eye Saver mode.")
        }
        if current == target { return current }
        guard write(UInt16(target.rawValue)) else { throw error("Unable to send the Eye Saver mode.") }
        pause(500_000)
        guard try read() == target else {
            throw error("The monitor did not confirm the change. Check that HDR is off.")
        }
        return target
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "EyeSaver.DDC", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    static func send(_ values: [UInt16], monitors: [DDCMonitor],
                     write: (Int, UInt16) -> Bool, pause: (UInt32) -> Void) throws {
        let target = try MonitorSupport.selectDDC(monitors)
        for (index, value) in values.enumerated() {
            if index > 0 { pause(300_000) }
            guard write(target, value) else {
                throw error("DDC write failed. The sequence stopped without retrying. Check the monitor connection.")
            }
        }
    }
}
