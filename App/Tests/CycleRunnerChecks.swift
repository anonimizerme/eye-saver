import Foundation

@main
struct CycleRunnerChecks {
    static func main() async throws {
        let suite = "EyeSaverTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(ControlMode.read(from: defaults) == nil)
        for mode in EyeSaverMode.allCases {
            defaults.set(mode.argument, forKey: ControlMode.key)
            precondition(ControlMode.read(from: defaults) == mode)
        }
        defaults.set("legacy", forKey: ControlMode.key)
        precondition(ControlMode.read(from: defaults) == nil)
        print("Control mode checks passed")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let helper = directory.appendingPathComponent("helper")
        let record = directory.appendingPathComponent("calls")
        try """
        #!/bin/sh
        /bin/sleep 0.1
        echo "diagnostic" >&2
        printf x >> '\(record.path)'
        case "$1" in
          --status) echo off ;;
          next) echo legacy ;;
          *) echo "$1" ;;
        esac
        """.write(to: helper, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper.path)
        let runner = CycleRunner()
        async let first: Void = runner.run(helper)
        async let duplicate: Void = runner.run(helper)
        _ = try await (first, duplicate)
        precondition(runner.legacy && runner.mode == nil)
        precondition((try? String(contentsOf: record, encoding: .utf8)) == "x", "Overlapping clicks must be ignored")
        try await runner.run(helper)
        precondition((try? String(contentsOf: record, encoding: .utf8)) == "xx", "A later click must run")

        let failure = directory.appendingPathComponent("failure")
        try "#!/bin/sh\nexit 3\n".write(to: failure, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: failure.path)
        do {
            try await runner.run(failure)
            preconditionFailure("Nonzero exit must fail")
        } catch {
            precondition((error as NSError).code == 3)
        }
        try await runner.run(helper)
        precondition((try? String(contentsOf: record, encoding: .utf8)) == "xxx", "Failure must release the busy state")

        do {
            try await runner.run(directory.appendingPathComponent("missing-helper"))
            preconditionFailure("A missing executable must fail")
        } catch {
            precondition((error as NSError).domain == "EyeSaver")
            precondition(error.localizedDescription == "Unable to start the monitor helper.",
                         "Process-launch errors must remain in English")
        }
        try await runner.run(helper)
        precondition((try? String(contentsOf: record, encoding: .utf8)) == "xxxx",
                     "Process-launch failure must release the busy state")
        let refresh = Task.immediate { try await runner.run(helper, command: "--status") }
        try await runner.run(helper, command: "high")
        try await refresh.value
        precondition(runner.mode == .high && !runner.legacy && runner.message == nil)
        precondition((try? String(contentsOf: record, encoding: .utf8)) == "xxxxxx",
                     "A refresh must not discard the following command")
        do {
            try await runner.run(helper, command: "unknown")
            preconditionFailure("Unknown helper output must fail")
        } catch {
            precondition(runner.mode == nil && !runner.legacy && runner.message != nil)
        }
        print("Cycle runner checks passed: duplicate suppression, later clicks, exit and launch failure recovery")
    }
}
