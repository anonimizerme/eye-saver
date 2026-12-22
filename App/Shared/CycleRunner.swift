import Foundation
import Observation

@MainActor
@Observable
final class CycleRunner {
    static let shared = CycleRunner()
    private var refresh: Task<Void, Error>?
    private(set) var running = false
    private(set) var mode: EyeSaverMode?
    private(set) var legacy = false
    private(set) var message: String?

    func perform(_ command: String) async throws {
        defer { ControlMode.publish(mode) }
        let availability = MonitorSupport.availability()
        guard availability.isAvailable else {
            report(availability.message)
            throw MonitorSupport.error(availability)
        }
        guard let helper = Bundle.main.url(forAuxiliaryExecutable: "ddc-key") else {
            let reason = "The monitor helper is missing from the app."
            report(reason)
            throw NSError(domain: "EyeSaver", code: 1, userInfo: [NSLocalizedDescriptionKey: reason])
        }
        try await run(helper, command: command)
    }

    func run(_ executable: URL, command: String = "next") async throws {
        if command == "--status" {
            guard !running, refresh == nil else { return }
            let task = Task {
                defer { refresh = nil }
                try await update(executable, command: command)
            }
            refresh = task
            try await task.value
        } else {
            // A background refresh must never swallow a button press.
            _ = try? await refresh?.value
            guard !running else { return }
            running = true
            defer { running = false }
            try await update(executable, command: command)
        }
    }

    private func report(_ reason: String) {
        mode = nil
        legacy = false
        message = reason
    }

    private func update(_ executable: URL, command: String) async throws {
        message = nil
        do {
            let result = try await launch(executable, command: command)
            mode = EyeSaverMode(argument: result)
            legacy = result == "legacy" && (command == "next" || command == "--status")
            guard legacy || mode != nil else {
                throw NSError(domain: "EyeSaver", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "Unknown response from the monitor helper."])
            }
        } catch {
            report(error.localizedDescription)
            throw error
        }
    }

    private func launch(_ executable: URL, command: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let output = Pipe()
            let errors = Pipe()
            process.executableURL = executable
            process.arguments = [command]
            process.standardOutput = output
            process.standardError = errors
            process.terminationHandler = { completed in
                let pipe = completed.terminationStatus == 0 ? output : errors
                let details = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if completed.terminationStatus == 0 {
                    continuation.resume(returning: details)
                } else {
                    NSLog("EyeSaver helper failed: %@", details)
                    let prefix = "Eye Saver: "
                    let reason = details.hasPrefix(prefix) ? String(details.dropFirst(prefix.count))
                        : "Unable to read or switch modes. Check the Samsung monitor's connection."
                    continuation.resume(throwing: NSError(domain: "EyeSaver", code: Int(completed.terminationStatus),
                        userInfo: [NSLocalizedDescriptionKey: reason]))
                }
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                NSLog("EyeSaver helper could not start: %@", error.localizedDescription)
                continuation.resume(throwing: NSError(domain: "EyeSaver", code: (error as NSError).code,
                    userInfo: [NSLocalizedDescriptionKey: "Unable to start the monitor helper."]))
            }
        }
    }
}
