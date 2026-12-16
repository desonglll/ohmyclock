import Foundation

/// Centralizes the fixed local storage directory so all builds (Debug, Xcode, build/, /Applications/)
/// read and write the exact same user preferences and typing analytics data.
public struct AppStoragePaths: Sendable {
    public let baseDirectory: URL

    public var settingsFileURL: URL {
        baseDirectory.appendingPathComponent("settings.json", isDirectory: false)
    }

    public var typingStatsFileURL: URL {
        baseDirectory.appendingPathComponent("typing-stats.json", isDirectory: false)
    }

    /// Standard macOS fixed storage path: `~/Library/Application Support/ohmyclock/`
    public static var standard: AppStoragePaths {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return AppStoragePaths(baseDirectory: appSupport.appendingPathComponent("ohmyclock", isDirectory: true))
    }

    public init(baseDirectory: URL) {
        self.baseDirectory = baseDirectory
    }

    /// Ensures the storage directory exists on disk.
    public func ensureDirectoryExists() throws {
        try FileManager.default.createDirectory(
            at: baseDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    /// Human-friendly tilde path for display in Settings UI.
    public var displayPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let full = baseDirectory.path
        if full.hasPrefix(home) {
            return "~" + full.dropFirst(home.count)
        }
        return full
    }
}
