enum EyeSaverMode: Int, CaseIterable, Sendable {
    case off = 0, low = 1, high = 2

    var argument: String {
        switch self {
        case .off: "off"
        case .low: "low"
        case .high: "high"
        }
    }

    init?(argument: String) {
        guard let mode = Self.allCases.first(where: { $0.argument == argument }) else { return nil }
        self = mode
    }
}
