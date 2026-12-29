import CryptoKit
import Foundation

/// Runs a command of the user with the transcript, for example a script or a shortcut.
struct TranscriptCommand {
    enum Failure: LocalizedError, Equatable {
        case notApproved
        case tookTooLong
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .notApproved: "This power mode came with a command. Open the power mode and save it to allow the command."
            case .tookTooLong: "The command took too long and was stopped."
            case .failed(let reason): reason.isEmpty ? "The command failed." : "The command failed: \(reason)"
            }
        }
    }

    let command: String
    var limit: TimeInterval = 60

    /// The command gets the words on its standard input and as MINDMIC_TRANSCRIPT, never as part of the command itself.
    /// - Returns: What the command printed.
    func run(with transcript: String, in defaults: UserDefaults = .standard) async throws -> String {
        guard Self.isApproved(command, in: defaults) else { throw Failure.notApproved }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("command-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        // Files instead of pipes: a command that does not read its input, or prints a lot, can't block anything.
        let input = folder.appendingPathComponent("in"), output = folder.appendingPathComponent("out"), errors = folder.appendingPathComponent("err")
        try Data(transcript.utf8).write(to: input)
        try Data().write(to: output)
        try Data().write(to: errors)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        // A login shell, so commands are found like in Terminal.
        process.arguments = ["-l", "-c", command]
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.environment = ProcessInfo.processInfo.environment.merging(["MINDMIC_TRANSCRIPT": transcript]) { $1 }
        process.standardInput = try FileHandle(forReadingFrom: input)
        process.standardOutput = try FileHandle(forWritingTo: output)
        process.standardError = try FileHandle(forWritingTo: errors)
        try process.run()

        let start = Date()
        while process.isRunning {
            if Date().timeIntervalSince(start) > limit {
                process.terminate()
                throw Failure.tookTooLong
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
        guard process.terminationStatus == 0 else {
            let text = (try? String(contentsOf: errors, encoding: .utf8)) ?? ""
            let line = text.split(separator: "\n").last.map(String.init) ?? ""
            throw Failure.failed(String(line.prefix(140)))
        }
        return String(decoding: try Data(contentsOf: output), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Approval

    private static let approvedKey = "ApprovedCommands"

    /// Power modes can come from a settings file of someone else, so a command only runs once it was saved on this Mac.
    static func approve(_ command: String, in defaults: UserDefaults = .standard) {
        var approved = Set(defaults.stringArray(forKey: approvedKey) ?? [])
        approved.insert(fingerprint(command))
        defaults.set(Array(approved), forKey: approvedKey)
    }

    static func isApproved(_ command: String, in defaults: UserDefaults = .standard) -> Bool {
        defaults.stringArray(forKey: approvedKey)?.contains(fingerprint(command)) == true
    }

    private static func fingerprint(_ command: String) -> String {
        SHA256.hash(data: Data(command.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
