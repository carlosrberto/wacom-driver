import Foundation

/// The launch agent that starts the driver at login and restarts it after a
/// crash. The app writes and removes it itself, for the settings switch and
/// for `make install`.
struct LoginItem {
    static let label = "com.carlosroberto.wacom-driver"

    /// The copy of the driver to start: this one, unless a test says otherwise.
    var executable = Bundle.main.executablePath ?? ""
    var agentURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents/\(LoginItem.label).plist")
    var logPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/WacomDriver.log").path

    /// Only an installed copy may register itself. A build folder's copy is
    /// replaced or deleted by the next build, and would leave a login item
    /// pointing at nothing.
    var canEnable: Bool {
        executable.hasSuffix(".app/Contents/MacOS/WacomDriver")
            && !executable.contains("/DerivedData/")
            && !executable.contains("/Build/Products/")
    }

    /// The copy the installed agent starts, if there is an agent.
    var registeredExecutable: String? {
        guard let data = try? Data(contentsOf: agentURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return (plist["ProgramArguments"] as? [String])?.first
    }

    /// True when the agent exists and starts this copy.
    var isEnabled: Bool {
        registeredExecutable == executable
    }

    var propertyList: [String: Any] {
        [
            "Label": Self.label,
            "ProgramArguments": [executable],
            "AssociatedBundleIdentifiers": Self.label,
            "RunAtLoad": true,
            // Start again after a crash, but not after Quit, which exits cleanly.
            "KeepAlive": ["SuccessfulExit": false],
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua",
            "StandardErrorPath": logPath,
        ]
    }

    func enable() throws {
        guard canEnable else { throw Failure.notInstalled }
        let manager = FileManager.default
        try manager.createDirectory(at: agentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.createDirectory(
            at: URL(fileURLWithPath: logPath).deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: propertyList, format: .xml, options: 0)
        try data.write(to: agentURL, options: .atomic)
    }

    /// Removes the agent, so the driver is not started at the next login. A
    /// copy launchd is already running keeps running until then.
    func disable() throws {
        if FileManager.default.fileExists(atPath: agentURL.path) {
            try FileManager.default.removeItem(at: agentURL)
        }
    }

    enum Failure: LocalizedError {
        case notInstalled

        var errorDescription: String? {
            "Start at login is only available in a copy installed in the Applications folder."
        }
    }
}
