import AppKit
import Foundation

/// Lightweight, non-blocking macOS CLI launcher for ohmyclock.
/// Installed via Homebrew Cask (`binary ".../Contents/MacOS/ohmyclock-cli", target: "ohmyclock"`).
enum OhMyClockCLI {
    static let bundleID = "com.ohmyclock.app"

    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let appURL = resolveEnclosingAppURL()

        guard let command = args.first?.lowercased() else {
            launchApp(appURL: appURL)
            return
        }

        switch command {
        case "-h", "--help", "help":
            printHelp()

        case "-v", "--version", "version":
            print("ohmyclock \(resolveVersion(appURL: appURL))")

        case "open", "start", "launch":
            launchApp(appURL: appURL)

        case "quit", "stop", "exit":
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            if running.isEmpty {
                print("ohmyclock is not running.")
            } else {
                for app in running {
                    app.terminate()
                }
            }

        case "focus":
            let sub = args.dropFirst().first?.lowercased()
            if let sub {
                if let mins = Int(sub), mins >= 1 {
                    sendURL("ohmyclock://focus?minutes=\(min(mins, 180))", appURL: appURL)
                } else if ["pause", "resume", "stop", "end", "picker"].contains(sub) {
                    sendURL("ohmyclock://focus?action=\(sub)", appURL: appURL)
                } else {
                    fputs("Invalid focus argument '\(sub)'. Try: ohmyclock focus 25 | pause | resume | stop\n", stderr)
                    Darwin.exit(1)
                }
            } else {
                sendURL("ohmyclock://focus?action=picker", appURL: appURL)
            }

        case "standby", "fullscreen":
            let state = args.dropFirst().first?.lowercased() ?? "toggle"
            sendURL("ohmyclock://standby?state=\(state)", appURL: appURL)

        case "privacy":
            let state = args.dropFirst().first?.lowercased() ?? "toggle"
            sendURL("ohmyclock://privacy?state=\(state)", appURL: appURL)

        case "audioglow", "audio", "aura":
            let state = args.dropFirst().first?.lowercased() ?? "toggle"
            sendURL("ohmyclock://audioglow?state=\(state)", appURL: appURL)

        case "clock":
            let state = args.dropFirst().first?.lowercased() ?? "toggle"
            sendURL("ohmyclock://clock?state=\(state)", appURL: appURL)

        case "style":
            guard let name = args.dropFirst().first else {
                fputs("Missing style name. Try: ohmyclock style digital | analog | flip\n", stderr)
                Darwin.exit(1)
            }
            sendURL("ohmyclock://style?name=\(name)", appURL: appURL)

        case "theme":
            guard let name = args.dropFirst().first else {
                fputs("Missing theme name. Try: ohmyclock theme standByClassic | nightRed | warmAmber | graphite\n", stderr)
                Darwin.exit(1)
            }
            sendURL("ohmyclock://theme?name=\(name)", appURL: appURL)

        case "font", "typography":
            guard let name = args.dropFirst().first else {
                fputs("Missing font style. Try: ohmyclock font rounded | tall | swiss | serif | light | mono\n", stderr)
                Darwin.exit(1)
            }
            sendURL("ohmyclock://font?name=\(name)", appURL: appURL)

        case "insights", "stats":
            sendURL("ohmyclock://insights", appURL: appURL)

        case "settings", "preferences", "prefs":
            sendURL("ohmyclock://settings", appURL: appURL)

        case "doctor", "debug":
            runDoctor(appURL: appURL)

        default:
            fputs("Unknown command '\(command)'. Run 'ohmyclock --help' for usage.\n", stderr)
            Darwin.exit(1)
        }
    }

    /// Resolves `.../ohmyclock.app` even when invoked via a Homebrew symlink like `/opt/homebrew/bin/ohmyclock`.
    private static func resolveEnclosingAppURL() -> URL? {
        let execPath = CommandLine.arguments.first ?? ""
        let resolved = URL(fileURLWithPath: execPath).resolvingSymlinksInPath()
        // Expected path: <App>.app/Contents/MacOS/ohmyclock-cli
        let candidate = resolved
            .deletingLastPathComponent() // MacOS
            .deletingLastPathComponent() // Contents
            .deletingLastPathComponent() // ohmyclock.app
        if candidate.pathExtension == "app" && FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }
        let standardApp = URL(fileURLWithPath: "/Applications/ohmyclock.app")
        if FileManager.default.fileExists(atPath: standardApp.path) {
            return standardApp
        }
        return nil
    }

    private static func resolveVersion(appURL: URL?) -> String {
        if let appURL,
           let bundle = Bundle(url: appURL),
           let ver = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            return ver
        }
        return "1.2.1"
    }

    private static func launchApp(appURL: URL?) {
        var openArgs: [String] = []
        if let appURL {
            openArgs = [appURL.path]
        } else {
            openArgs = ["-b", bundleID]
        }
        runOpen(arguments: openArgs)
    }

    private static func sendURL(_ rawURL: String, appURL: URL?) {
        // Ensure app is running or open URL directly via LaunchServices targeted at our app bundle
        var openArgs: [String] = []
        if let appURL {
            openArgs = ["-a", appURL.path, rawURL]
        } else {
            openArgs = ["-b", bundleID, rawURL]
        }
        runOpen(arguments: openArgs)
    }

    private static func runOpen(arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = arguments
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 {
                Darwin.exit(process.terminationStatus)
            }
        } catch {
            fputs("Failed to launch ohmyclock: \(error.localizedDescription)\n", stderr)
            Darwin.exit(1)
        }
    }

    private static func runDoctor(appURL: URL?) {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        print("ohmyclock doctor")
        print("  macOS:           \(os)")
        print("  Version:         \(resolveVersion(appURL: appURL))")
        print("  App bundle:      \(appURL?.path ?? "NOT FOUND")")
        if let appURL {
            let resBundle = appURL
                .appendingPathComponent("Contents/Resources/ohmyclock_OhMyClockCore.bundle")
            print("  Resource bundle: \(FileManager.default.fileExists(atPath: resBundle.path) ? "OK" : "MISSING")")
            print("  spctl check:     \(captureOutput("/usr/sbin/spctl", ["-a", "-vvv", appURL.path]))")
        }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        print("  Running PIDs:    \(running.isEmpty ? "none" : running.map { "\($0.processIdentifier)" }.joined(separator: ", "))")
        print("  Tip: To see live crash/stdout logs, run:")
        if let appURL {
            print("    \"\(appURL.path)/Contents/MacOS/ohmyclock\"")
        }
    }

    private static func captureOutput(_ executable: String, _ args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do {
            try p.run()
            p.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(decoding: data, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " | ")
        } catch {
            return "error: \(error.localizedDescription)"
        }
    }

    private static func printHelp() {
        print("""
        ohmyclock — StandBy-inspired floating clock & typing analytics CLI

        Usage:
          ohmyclock                          Launch ohmyclock in the background
          ohmyclock focus [minutes]          Start Focus Timer (e.g. 'ohmyclock focus 25') or open Quick Picker
          ohmyclock focus pause|resume|stop  Control active Focus Timer
          ohmyclock standby [on|off|toggle]  Toggle Fullscreen StandBy mode
          ohmyclock audioglow [on|off|toggle] Toggle Audio Reactive Ambient Glow
          ohmyclock privacy [on|off|toggle]  Toggle one-click Privacy Pause
          ohmyclock clock [show|hide|toggle] Show or hide floating clock
          ohmyclock style <digital|analog|flip>
          ohmyclock theme <standByClassic|nightRed|warmAmber|graphite>
          ohmyclock font <rounded|tall|swiss|serif|light|mono>
          ohmyclock insights                 Open Typing Insights dashboard
          ohmyclock settings                 Open Preferences window
          ohmyclock doctor                   Print diagnostic info (macOS, bundle, Gatekeeper)
          ohmyclock quit                     Quit ohmyclock
          ohmyclock --version                Print version
          ohmyclock --help                   Show this help
        """)
    }
}

OhMyClockCLI.main()
