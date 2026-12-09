import Testing
@testable import SRDConverterCore

struct MarkdownTests {
    @Test func joinsParagraphsWithBlankLines() {
        #expect(Markdown.join(["First.", "Second."]) == "First.\n\nSecond.")
    }

    @Test func keepsListAndTableLinesTogether() {
        let joined = Markdown.join(["Intro.", "- one", "- two", "| a | b |", "|---|---|", "After."])
        #expect(joined == "Intro.\n\n- one\n- two\n| a | b |\n|---|---|\n\nAfter.")
    }

    @Test func headingLinesBecomeBold() {
        #expect(Markdown.join(["Intro.", "##### Statistics", "| a |"]) == "Intro.\n\n**Statistics**\n\n| a |")
    }

    @Test func skipsBlankLines() {
        #expect(Markdown.join(["One.", "  ", "", "Two."]) == "One.\n\nTwo.")
    }

    @Test func extractsSectionUntilNextSameLevelHeading() throws {
        let source = """
        ## Combat
        Intro.
        ### Dash
        You move.

        Twice.
        ### Dodge
        You dodge.
        """
        let dash = try #require(Markdown.section(source, heading: "Dash"))
        #expect(dash == "You move.\n\nTwice.")
    }

    @Test func turnsInnerHeadingsIntoBold() throws {
        let source = """
        ## Damage
        Intro.
        ### Death Saving Throws
        Roll a d20.
        #### Rolling 1 or 20
        Special.
        ### Instant Death
        Gone.
        """
        let saves = try #require(Markdown.section(source, heading: "Death Saving Throws"))
        #expect(saves == "Roll a d20.\n\n**Rolling 1 or 20**\n\nSpecial.")
    }

    @Test func reflowsWrappedLinesInsideAParagraph() throws {
        let source = """
        ### Grappling
        Contested by your Strength
        (Athletics) check.

        - first
        - second
        """
        let grappling = try #require(Markdown.section(source, heading: "Grappling"))
        #expect(grappling == "Contested by your Strength (Athletics) check.\n\n- first\n- second")
    }

    @Test func missingOrEmptySectionIsNil() {
        #expect(Markdown.section("## A\n### B\n### C\nText.", heading: "Missing") == nil)
        #expect(Markdown.section("## A\n### B\n### C\nText.", heading: "B") == nil)
    }
}
