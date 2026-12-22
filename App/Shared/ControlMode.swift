import Foundation
import Security
import WidgetKit

enum ControlMode {
    static let kind = "local.eyesaver.modes"
    static let key = "confirmedMode"

    private static let defaults: UserDefaults? = {
        guard let task = SecTaskCreateFromSelf(nil),
              let groups = SecTaskCopyValueForEntitlement(task, "com.apple.security.application-groups" as CFString, nil) as? [String],
              let group = groups.first, !group.hasPrefix(".") else { return nil }
        return UserDefaults(suiteName: group)
    }()

    static func read(from store: UserDefaults? = defaults) -> EyeSaverMode? {
        store?.string(forKey: key).flatMap(EyeSaverMode.init(argument:))
    }

    static func publish(_ mode: EyeSaverMode?) {
        guard let defaults, read() != mode else { return }
        defaults.set(mode?.argument, forKey: key)
        ControlCenter.shared.reloadControls(ofKind: kind)
    }
}
