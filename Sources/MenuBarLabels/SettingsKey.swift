/// The keys of the app's settings in UserDefaults.
enum SettingsKey {
    /// Seconds to wait before a label shows (Double).
    static let labelDelay = "labelDelay"
    /// Names the person gave to icons, by `MenuBarIcon.key` ([String: String]).
    static let customNames = "customNames"
    /// Set once the login item was added at the first launch (Bool).
    static let didRegisterLoginItem = "didRegisterLoginItem"
}
