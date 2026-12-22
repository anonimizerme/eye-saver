import AppIntents
import Foundation

struct CycleEyeSaverControlIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Cycle Eye Saver mode"
    static var supportedModes: IntentModes { .background }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Enabled") var value: Bool

    func perform() async throws -> some IntentResult {
        // The toggle highlights both active levels. Only the monitor knows which mode comes next.
        try await CycleRunner.shared.perform("next")
        return .result()
    }
}

struct NextEyeSaverIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Eye Saver mode"
    static let description = IntentDescription("Cycle the Samsung monitor's Eye Saver mode: Off, Low, High.")
    static var supportedModes: IntentModes { .background }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    func perform() async throws -> some IntentResult {
        try await CycleRunner.shared.perform("next")
        return .result()
    }
}

extension EyeSaverMode: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Eye Saver mode"
    static let caseDisplayRepresentations: [EyeSaverMode: DisplayRepresentation] = [
        .off: "Off", .low: "Low", .high: "High"
    ]

    var symbol: String {
        switch self {
        case .off: "eye.slash"
        case .low: "sun.horizon"
        case .high: "moon.stars.fill"
        }
    }
}

struct SetEyeSaverIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Eye Saver mode"
    static var supportedModes: IntentModes { .background }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "Mode") var mode: EyeSaverMode

    init() {}
    init(mode: EyeSaverMode) { self.mode = mode }

    func perform() async throws -> some IntentResult {
        try await CycleRunner.shared.perform(mode.argument)
        return .result()
    }
}
