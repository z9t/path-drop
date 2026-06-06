import AppKit
import CryptoKit
import Foundation

@MainActor
final class PathDropPadUpdater {
    static let shared = PathDropPadUpdater()

    private var updateTask: Task<Void, Never>?

    private init() {}

    func checkOnLaunch(reportStatus: @escaping (String) -> Void) {
        guard updateTask == nil else { return }

        updateTask = Task { [weak self] in
            guard let self else { return }
            await self.checkForUpdate(reportStatus: reportStatus)
        }
    }

    private func checkForUpdate(reportStatus: @escaping (String) -> Void) async {
        do {
            guard let feedURL = Bundle.main.updateFeedURL else { return }

            let release = try await fetchLatestRelease(from: feedURL)
            guard Version(release.tagName) > Version(Bundle.main.shortVersionString) else { return }
            guard let zipAsset = release.preferredZipAsset else {
                reportStatus("Update \(release.tagName) has no PathDropPad zip asset.")
                return
            }

            reportStatus("Downloading PathDropPad \(release.tagName)...")
            let downloadedZip = try await downloadAsset(zipAsset)

            if let checksumAsset = release.checksumAsset(for: zipAsset) {
                try await verifyChecksum(for: downloadedZip, checksumAsset: checksumAsset)
            }

            let newAppURL = try extractApp(from: downloadedZip)
            try installOnRelaunch(newAppURL: newAppURL)
            reportStatus("Installing PathDropPad \(release.tagName)...")
            NSApp.terminate(nil)
        } catch {
            reportStatus("Update check failed: \(error.localizedDescription)")
        }
    }

    private func fetchLatestRelease(from url: URL) async throws -> GitHubRelease {
        var request = URLRequest(url: url)
        request.setValue("PathDropPad", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw UpdateError.badResponse
        }

        return try JSONDecoder().decode(GitHubRelease.self, from: data)
    }

    private func downloadAsset(_ asset: GitHubRelease.Asset) async throws -> URL {
        guard asset.browserDownloadURL.scheme == "https" else {
            throw UpdateError.insecureDownloadURL
        }

        let (downloadURL, response) = try await URLSession.shared.download(from: asset.browserDownloadURL)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw UpdateError.badResponse
        }

        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("PathDropPad-\(UUID().uuidString)")
            .appendingPathExtension("zip")

        try FileManager.default.moveItem(at: downloadURL, to: destination)
        return destination
    }

    private func verifyChecksum(for archiveURL: URL, checksumAsset: GitHubRelease.Asset) async throws {
        let (checksumData, response) = try await URLSession.shared.data(from: checksumAsset.browserDownloadURL)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw UpdateError.badResponse
        }

        guard let checksumText = String(data: checksumData, encoding: .utf8),
              let expectedChecksum = checksumText
            .split(whereSeparator: { $0.isWhitespace })
            .first
            .map(String.init)?
            .lowercased(),
              expectedChecksum.count == 64 else {
            throw UpdateError.badChecksumFile
        }

        let archiveData = try Data(contentsOf: archiveURL)
        let actualChecksum = SHA256.hash(data: archiveData)
            .map { String(format: "%02x", $0) }
            .joined()

        guard actualChecksum == expectedChecksum else {
            throw UpdateError.checksumMismatch
        }
    }

    private func extractApp(from archiveURL: URL) throws -> URL {
        let stagingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PathDropPad-update-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: stagingDirectory, withIntermediateDirectories: true)

        try runProcess("/usr/bin/ditto", arguments: ["-x", "-k", archiveURL.path, stagingDirectory.path])

        let appURL = stagingDirectory.appendingPathComponent("PathDropPad.app", isDirectory: true)
        let executableURL = appURL.appendingPathComponent("Contents/MacOS/PathDropPad")
        guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
            throw UpdateError.invalidArchive
        }

        return appURL
    }

    private func installOnRelaunch(newAppURL: URL) throws {
        let currentAppURL = Bundle.main.bundleURL
        let installDirectory = currentAppURL.deletingLastPathComponent()

        guard FileManager.default.isWritableFile(atPath: installDirectory.path) else {
            throw UpdateError.installDirectoryNotWritable
        }

        let scriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("path-drop-pad-install-\(UUID().uuidString).sh")
        let script = """
        #!/bin/sh
        set -eu

        current_app="$1"
        new_app="$2"
        app_pid="$3"
        backup_app="${current_app}.previous"

        while kill -0 "$app_pid" 2>/dev/null; do
            sleep 0.2
        done

        rm -rf "$backup_app"
        if [ -d "$current_app" ]; then
            mv "$current_app" "$backup_app"
        fi

        cp -R "$new_app" "$current_app"
        xattr -dr com.apple.quarantine "$current_app" 2>/dev/null || true
        open "$current_app"

        rm -rf "$backup_app"
        rm -rf "$(dirname "$new_app")"
        rm -f "$0"
        """

        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            scriptURL.path,
            currentAppURL.path,
            newAppURL.path,
            String(ProcessInfo.processInfo.processIdentifier)
        ]
        try process.run()
    }

    private func runProcess(_ launchPath: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw UpdateError.processFailed(launchPath)
        }
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let assets: [Asset]

    struct Asset: Decodable {
        let name: String
        let browserDownloadURL: URL

        private enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    var preferredZipAsset: Asset? {
        assets.first { $0.name == "PathDropPad.app.zip" } ??
            assets.first { $0.name.hasSuffix(".zip") && $0.name.contains("PathDropPad") }
    }

    func checksumAsset(for zipAsset: Asset) -> Asset? {
        let expectedNames = [
            "\(zipAsset.name).sha256",
            zipAsset.name.replacingOccurrences(of: ".zip", with: ".sha256")
        ]
        return assets.first { expectedNames.contains($0.name) }
    }

    private enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case assets
    }
}

private struct Version: Comparable {
    private let parts: [Int]

    init(_ rawValue: String) {
        let numericPrefix = rawValue
            .drop { !$0.isNumber }
            .prefix { $0.isNumber || $0 == "." }

        self.parts = numericPrefix
            .split(separator: ".")
            .map { Int($0) ?? 0 }
    }

    static func < (lhs: Version, rhs: Version) -> Bool {
        let count = max(lhs.parts.count, rhs.parts.count)

        for index in 0..<count {
            let leftPart = index < lhs.parts.count ? lhs.parts[index] : 0
            let rightPart = index < rhs.parts.count ? rhs.parts[index] : 0

            if leftPart != rightPart {
                return leftPart < rightPart
            }
        }

        return false
    }
}

private enum UpdateError: LocalizedError {
    case badResponse
    case insecureDownloadURL
    case badChecksumFile
    case checksumMismatch
    case invalidArchive
    case installDirectoryNotWritable
    case processFailed(String)

    var errorDescription: String? {
        switch self {
        case .badResponse:
            return "GitHub returned an unexpected response."
        case .insecureDownloadURL:
            return "The update asset did not use HTTPS."
        case .badChecksumFile:
            return "The update checksum file is invalid."
        case .checksumMismatch:
            return "The update checksum did not match."
        case .invalidArchive:
            return "The update archive did not contain PathDropPad.app."
        case .installDirectoryNotWritable:
            return "The app's install folder is not writable."
        case .processFailed(let command):
            return "\(command) failed."
        }
    }
}

private extension Bundle {
    var updateFeedURL: URL? {
        guard let value = object(forInfoDictionaryKey: "PathDropPadUpdateFeedURL") as? String,
              !value.isEmpty else {
            return nil
        }
        return URL(string: value)
    }

    var shortVersionString: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }
}
