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

        case "insights", "stats":
            sendURL("ohmyclock://insights", appURL: appURL)

        case "settings", "preferences", "prefs":
            sendURL("ohmyclock://settings", appURL: appURL)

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

    private static func printHelp() {
        print("""
        ohmyclock — StandBy-inspired floating clock & typing analytics CLI

        Usage:
          ohmyclock                          Launch ohmyclock in the background
          ohmyclock focus [minutes]          Start Focus Timer (e.g. 'ohmyclock focus 25') or open Quick Picker
          ohmyclock focus pause|resume|stop  Control active Focus Timer
          ohmyclock standby [on|off|toggle]  Toggle Fullscreen StandBy mode
          ohmyclock privacy [on|off|toggle]  Toggle one-click Privacy Pause
          ohmyclock clock [show|hide|toggle] Show or hide floating clock
          ohmyclock style <digital|analog|flip>
          ohmyclock theme <standByClassic|nightRed|warmAmber|graphite>
          ohmyclock insights                 Open Typing Insights dashboard
          ohmyclock settings                 Open Preferences window
          ohmyclock quit                     Quit ohmyclock
          ohmyclock --version                Print version
          ohmyclock --help                   Show this help
        """)
    }
}

OhMyClockCLI.main()
