import Foundation
import Observation

/// Pure semantic version value (`major.minor.patch`) supporting strict ordering and `v`-prefixed tags.
public struct SemanticVersion: Equatable, Comparable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int, patch: Int) {
        self.major = max(0, major)
        self.minor = max(0, minor)
        self.patch = max(0, patch)
    }

    public init?(parsing raw: String) {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
            .split(separator: "-", maxSplits: 1)
            .first
            .map(String.init) ?? ""

        let parts = cleaned.split(separator: ".").compactMap { Int($0) }
        guard !parts.isEmpty, parts.count <= 3 else { return nil }
        self.major = max(0, parts[0])
        self.minor = parts.count > 1 ? max(0, parts[1]) : 0
        self.patch = parts.count > 2 ? max(0, parts[2]) : 0
    }

    public var description: String {
        "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }
}

public enum UpdateCheckStatus: Equatable, Sendable {
    case idle
    case checking
    case upToDate(current: String)
    case updateAvailable(latestTag: String, releaseURL: URL)
    case failed(message: String)
}

private struct GitHubLatestReleasePayload: Decodable {
    let tag_name: String
    let html_url: String
}

/// Zero-dependency GitHub Releases update checker built directly on Apple's `URLSession`.
@MainActor
@Observable
public final class UpdateCheckerService {
    public private(set) var status: UpdateCheckStatus = .idle

    public let repositorySlug: String
    public let currentVersionString: String

    public init(
        repositorySlug: String = "desonglll/ohmyclock",
        currentVersionString: String? = nil
    ) {
        self.repositorySlug = repositorySlug
        if let currentVersionString {
            self.currentVersionString = currentVersionString
        } else if let bundleVer = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                  !bundleVer.isEmpty {
            self.currentVersionString = bundleVer
        } else {
            self.currentVersionString = "1.2.0"
        }
    }

    public var latestReleaseURL: URL? {
        if case .updateAvailable(_, let url) = status {
            return url
        }
        return URL(string: "https://github.com/\(repositorySlug)/releases/latest")
    }

    public func checkForUpdates() {
        guard status != .checking else { return }
        status = .checking

        let slug = repositorySlug
        let current = currentVersionString
        Task {
            let outcome = await Self.fetchLatestRelease(repositorySlug: slug, currentVersion: current)
            self.status = outcome
        }
    }

    private nonisolated static func fetchLatestRelease(
        repositorySlug: String,
        currentVersion: String
    ) async -> UpdateCheckStatus {
        guard let apiURL = URL(string: "https://api.github.com/repos/\(repositorySlug)/releases/latest") else {
            return .failed(message: "Invalid URL")
        }

        var request = URLRequest(url: apiURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ohmyclock/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                return .failed(message: "HTTP \(code)")
            }
            let payload = try JSONDecoder().decode(GitHubLatestReleasePayload.self, from: data)
            guard let latest = SemanticVersion(parsing: payload.tag_name),
                  let current = SemanticVersion(parsing: currentVersion) else {
                return .upToDate(current: currentVersion)
            }
            if latest > current, let url = URL(string: payload.html_url) {
                return .updateAvailable(latestTag: payload.tag_name, releaseURL: url)
            }
            return .upToDate(current: currentVersion)
        } catch {
            return .failed(message: error.localizedDescription)
        }
    }
}
