import ArgumentParser

@main
struct EvalHarness: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "eval-harness",
        abstract: "Phase 0 speech evaluation for Rules Lawyer.",
        subcommands: [Transcribe.self, Score.self]
    )
}
