import ArgumentParser
import Foundation

@main
struct AppleMapsCLI: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "applemaps",
        abstract: "Agent-first Apple Maps CLI for macOS",
        discussion: """
        Discover exact commands and options with applemaps <command> --help.
        Operational output is JSON by default; --json-schema describes the selected
        command without performing the operation. Diagnostics go to stderr.
        Exit codes: 0 success, 1 invalid input, 2 network/API error, 3 no results.
        Data queries use MapKit; open and pin launch Maps and do not verify routes.
        """,
        version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev",
        subcommands: [
            GeocodeCommand.self,
            ReverseCommand.self,
            SearchCommand.self,
            CompleteCommand.self,
            DirectionsCommand.self,
            ETACommand.self,
            OpenCommand.self,
            PinCommand.self,
            CategoriesCommand.self,
            CompletionsCommand.self
        ]
    )

    // Resolve help against the declared command tree before passthrough
    // coordinate parsing, service initialization or Maps URL dispatch.
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let options = Array(arguments.prefix(while: { $0 != "--" }))
        let flags = ["--help", "-h", "--version"]
        if arguments.isEmpty || arguments.first == "help" || options.contains(where: { flags.contains($0) }) {
            let path: [String]
            if arguments.first == "help" {
                path = Array(arguments.dropFirst())
            } else if arguments.isEmpty {
                path = []
            } else {
                guard options.count == arguments.count,
                      let last = options.last, flags.contains(last),
                      options.filter({ flags.contains($0) }).count == 1 else {
                    invalidUsage()
                    return
                }
                path = Array(options.dropLast())
            }
            var command: any ParsableCommand.Type = Self.self
            for token in path {
                guard let child = command.configuration.subcommands.first(where: {
                    $0.configuration.commandName == token
                }) else {
                    invalidUsage()
                    return
                }
                command = child
            }
            if arguments.first != "help", options.last == "--version" {
                print(configuration.version)
            } else {
                print(helpMessage(for: command, includeHidden: false))
            }
            return
        }

        // ArgumentParser reserves EX_USAGE (64); the public CLI contract uses 1.
        // Preserve normal command exit codes and completion-script clean exits.
        var command: any ParsableCommand
        do {
            command = try parseAsRoot(arguments)
        } catch {
            if exitCode(for: error).isSuccess {
                exit(withError: error)
            } else {
                invalidUsage()
            }
            return
        }
        do {
            if var asyncCommand = command as? any AsyncParsableCommand {
                try await asyncCommand.run()
            } else {
                try command.run()
            }
        } catch {
            exit(withError: error)
        }
    }

    private static func invalidUsage() {
        StderrOutput().writeLine("Invalid command-line arguments; see applemaps --help.")
        exit(withError: ExitCode(rawValue: 1))
    }
}
