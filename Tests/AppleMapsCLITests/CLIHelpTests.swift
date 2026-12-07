import ArgumentParser
import Foundation
import Testing
@testable import AppleMapsCLI

@Suite("Executable discovery")
struct CLIHelpTests {
    private struct Result {
        let status: Int32
        let stdout: String
        let stderr: String
    }

    private func withIsolatedCLI(_ body: (URL, URL) throws -> Void) throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let executable = root.appendingPathComponent(".build/debug/applemaps")
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("applemaps-help-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(executable, directory)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    private func invoke(_ args: [String], executable: URL, directory: URL) throws -> Result {
        let process = Process()
        process.executableURL = executable
        process.arguments = args
        process.currentDirectoryURL = directory
        process.environment = ["HOME": directory.path, "CFFIXED_USER_HOME": directory.path,
                               "PATH": "/usr/bin:/bin", "LC_ALL": "C"]
        process.standardInput = FileHandle.nullDevice
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()
        return Result(status: process.terminationStatus,
                      stdout: String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self),
                      stderr: String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
    }

    @Test
    func allCommandsExposeOfflineHelpAndAliases() throws {
        try withIsolatedCLI { executable, directory in
            let paths = [[]] + AppleMapsCLI.configuration.subcommands.compactMap {
                $0.configuration.commandName.map { [$0] }
            }
            for path in paths {
                let primary = try invoke(path + ["--help"], executable: executable, directory: directory)
                #expect(primary.status == 0)
                #expect(primary.stdout.contains("USAGE: applemaps"))
                #expect(primary.stderr.isEmpty)
                for args in [path + ["-h"], ["help"] + path] {
                    let alias = try invoke(args, executable: executable, directory: directory)
                    #expect(alias.status == 0)
                    #expect(alias.stdout == primary.stdout)
                    #expect(alias.stderr.isEmpty)
                }
            }
            let version = try invoke(["--version"], executable: executable, directory: directory)
            #expect(version.status == 0)
            #expect(!version.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(version.stderr.isEmpty)
        }
    }

    @Test
    func malformedDiscoveryDoesNotDispatch() throws {
        try withIsolatedCLI { executable, directory in
            for args in [
                ["unknown", "--help"], ["--help", "search"], ["help", "unknown"],
                ["help", "search", "unknown"], ["help", "reverse pin"],
                ["reverse", "0", "0", "--help"], ["pin", "0", "0", "--help"],
                ["open", "--search", "example", "--help"], ["--version", "--help"],
                ["unknown-command"], ["search", "--unknown-option"],
            ] {
                let result = try invoke(args, executable: executable, directory: directory)
                #expect(result.status == 1, "\(args)")
                #expect(result.stdout.isEmpty)
                #expect(!result.stderr.isEmpty)
            }
        }
    }
}
