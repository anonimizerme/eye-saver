import OSLog
import SwiftUI
import WidgetKit

@main
struct EyeSaverControls: WidgetBundle {
    var body: some Widget {
        EyeSaverControl()
    }
}

private struct ModeProvider: ControlValueProvider {
    var previewValue: EyeSaverMode? { nil }

    func currentValue() async throws -> EyeSaverMode? {
        let mode = ControlMode.read()
        Logger(subsystem: "local.eyesaver.app.control", category: "Mode")
            .info("Control mode: \(mode?.argument ?? "unknown", privacy: .public)")
        return mode
    }
}

private struct EyeSaverControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: ControlMode.kind, provider: ModeProvider()) { mode in
            ControlWidgetToggle("Eye Saver", isOn: mode == .low || mode == .high,
                                action: CycleEyeSaverControlIntent()) { _ in
                Label(mode?.argument.capitalized ?? "Next mode", systemImage: mode?.symbol ?? "eye")
                    .controlWidgetActionHint("Advance to the next Eye Saver mode")
            }
            .tint(mode == .low ? .yellow : mode == .high ? .orange : .gray)
        }
        .displayName("Eye Saver Modes")
        .description("Cycle the monitor’s Eye Saver mode: Off → Low → High → Off.")
    }
}
