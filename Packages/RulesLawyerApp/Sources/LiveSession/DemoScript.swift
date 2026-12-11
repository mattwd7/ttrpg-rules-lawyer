/// Table talk for the demo engine (launch argument `-demo`). It exercises every highlight kind:
/// cards, chips, a fuzzy match ("Eldridge blast"), voice commands, a line with no matches, and a "Couldn't find."
/// `CorrectionsUITests` relies on the wording of the "vein", "dash", and "concentrating" lines.
public enum DemoScript {
    public static let lines = [
        "Okay, I'm gonna sprint toward that long sword.",
        "The goblin is grappled, so you have advantage on the attack.",
        "Rules lawyer, look up the stunned condition.",
        "Then I cast fireball, an Eldridge blast.",
        "Can I take the dodge action as a bonus action?",
        "I cast vein on the rug.",
        "Rules lawyer, what does dash do?",
        "She's still concentrating on hold person.",
        "Rules lawyer, look up the toll the dead spell.",
    ]
}
