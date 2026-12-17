import Foundation

public final class UserDefaultsSettingsStore: SettingsStoring {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "com.voltguard.settings.v1") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> GuardSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(GuardSettings.self, from: data)
        else {
            return .defaultSettings
        }
        return decoded
    }

    public func save(_ settings: GuardSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: key)
        }
    }
}
