import ArgumentParser
import Foundation

struct ETACommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "eta",
        abstract: "Get travel time estimates to one or more destinations.",
        discussion: """
        Requires --from and at least one --to. Repeat --to for independent estimates
        from the same origin, not consecutive itinerary legs. Distances are meters and
        durations are seconds. Estimates depend on current MapKit availability.
        """
    )

    @Option(name: .long, help: "Origin location query or coordinate in 'lat,lon' format")
    var from: String?

    @Option(name: .long, help: "Destination query (repeat --to for multiple destinations)")
    var to: [String] = []

    @Option(name: .long, help: "Transport mode: driving, walking, transit, cycling")
    var mode: String = TransportMode.driving.rawValue

    @Option(name: .long, help: "Comma-separated JSON fields to include in output")
    var fields: String?

    @Flag(name: .long, help: "Force pretty-printed JSON output")
    var pretty: Bool = false

    @Flag(name: .long, help: "Print command input/output JSON schema and exit")
    var jsonSchema: Bool = false

    mutating func run() async throws {
        let runner = ETARunner(etaService: MapKitETAService())

        do {
            if jsonSchema {
                let output = try CommandSchemaOutput.render(
                    command: "eta",
                    pretty: pretty,
                    fields: fields
                )
                print(output)
                return
            }

            guard let from, !from.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CLIError.user("ETA requires --from unless using --json-schema.")
            }

            let parsedMode = try parseMode(mode)
            let response = try await runner.execute(
                from: from,
                to: to,
                mode: parsedMode
            )
            let output = try JSONOutputFormatter.format(
                response,
                forcePretty: pretty,
                fields: fields
            )
            print(output)
        } catch let error as CLIError {
            StderrOutput().writeLine(error.message)
            throw ExitCode(rawValue: error.exitCode)
        } catch let error as JSONOutputFormatterError {
            switch error {
            case .invalidUTF8:
                StderrOutput().writeLine("Failed to encode JSON output as UTF-8.")
                throw ExitCode(rawValue: 2)
            case let .invalidFields(message):
                StderrOutput().writeLine(message)
                throw ExitCode(rawValue: 1)
            }
        } catch {
            StderrOutput().writeLine("Unexpected eta command failure: \(error.localizedDescription)")
            throw ExitCode(rawValue: 2)
        }
    }

    private func parseMode(_ rawValue: String) throws -> TransportMode {
        let normalized = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard let mode = TransportMode(rawValue: normalized) else {
            throw CLIError.user("Mode must be one of: driving, walking, transit, cycling.")
        }

        return mode
    }
}
