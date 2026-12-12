# TTRPG Rules Lawyer

A live 5E rules reference for the game table. Rules Lawyer sits on an iPad in the middle of the table, listens to the session, and puts the rules for every condition, spell, action, and item people mention in front of you. Nobody has to stop the game to search the web.

<video src="docs/media/demo.mp4" controls muted width="100%"></video>

[Watch the demo video](https://github.com/user-attachments/assets/60c1ec3e-695e-4870-b777-afbf3c617318)

## What it does

- **Listens and detects.** It transcribes the table's conversation on the device and highlights rules terms as they're spoken: "the goblin is *grappled*", "I cast *fireball*".
- **Builds a feed.** Each heard term is added to a list on the left. Tap one to read the full rules text in the reading pane on the right, large enough to read aloud across the table.
- **Answers when asked.** Say "Rules Lawyer, look up the stunned condition" and that entry comes straight up.
- **Pins and mutes.** Pin the entries you need to keep handy. Mute terms that come up too often, with undo.
- **Searches.** Look up any term by hand across all enabled packs, including muted ones.
- **Learns your table.** If speech recognition mishears a word, long-press it in the transcript strip and map it to the right term. If a term is missing, add it as a new entry.
- **Takes your content.** Import JSON content packs, or write your own entries and export them as a pack.

### Privacy

Speech recognition runs on the device using Apple's `SpeechTranscriber`. Rules Lawyer never saves audio or transcripts. The transcript is held in memory for roughly the last three minutes of speech.

## Using the app

1. **Place the iPad** flat in the middle of the table, ideally plugged in.
2. **Open the app.** It starts listening and shows a listening indicator. The first launch asks for microphone and speech recognition permission, and may download Apple's speech model.
3. **Play.** Terms appear in the feed as people say them. The transcript strip shows what was heard, with matched terms highlighted.
4. **Read.** Tap a term in the feed to read it in the reader. Hand the iPad around or read it out.
5. **Ask.** Say "Rules Lawyer, look up ..." for a specific term, or use search.
6. **Tidy up.** Pin entries to keep them, mute noisy terms, and fix mishearings from the transcript strip.

### Content

The bundled pack is the SRD 5.1 (2014 rules), covering conditions, spells, actions, core rules, a curated set of class features and species traits, weapons, armor, and magic items. In **Settings** you can:

- Import, enable or disable, reorder, or delete content packs.
- Manage **My Entries**, your own editable pack. You can edit an entry from any pack, and your version overrides the original.
- Review the muted terms.
- Read the attributions and licenses.

Rules Lawyer doesn't host or recommend third-party packs. You're responsible for the content you import.

## Building

Requirements: Xcode with the iOS 26 / macOS 26 SDK, and an iPad on iPadOS 26 or later (or the iPad simulator).

```sh
open App/RulesLawyer.xcodeproj
```

To run on a physical iPad, set your signing team:

```sh
cp App/Config/Local.xcconfig.example App/Config/Local.xcconfig
# edit Local.xcconfig and set DEVELOPMENT_TEAM to your Apple Team ID
```

To try the app without a microphone, launch it with the `-demo` argument. It plays a scripted table conversation that exercises every highlight type (add the argument in the scheme's Run > Arguments).

### Tests

```sh
swift test --package-path Packages/RulesLawyerCore
swift test --package-path Packages/PackStore
swift test --package-path Packages/Listening
swift test --package-path Packages/RulesLawyerApp
```

UI tests are in `App/RulesLawyerUITests` and run from Xcode.

## Repository layout

| Path | Contents |
|---|---|
| `App/` | The Xcode project, app target, and UI tests |
| `Packages/RulesLawyerCore` | Content model, term matching, and the voice command parser |
| `Packages/PackStore` | SQLite storage (GRDB with FTS5), search, corrections |
| `Packages/Listening` | Audio input and speech transcription |
| `Packages/RulesLawyerApp` | Session logic (`LiveSession`) and SwiftUI views (`AppUI`) |
| `content/` | The generated SRD 5.1 content pack |
| `tools/srd-converter` | Builds the SRD pack from 5e-database plus a curated overlay |
| `tools/eval-harness` | Measures speech recognition accuracy on real table recordings |
| `tools/everyday-words` | Generates the everyday-word list used by correction warnings |
| `docs/` | Design specs, plans, and evaluation results |

## Licenses and attribution

- This work includes material from the System Reference Document 5.1 ("SRD 5.1") by Wizards of the Coast LLC, available at <https://dnd.wizards.com/resources/systems-reference-document>. The SRD 5.1 is licensed under the [Creative Commons Attribution 4.0 International License](https://creativecommons.org/licenses/by/4.0/legalcode).
- [5e-database](https://github.com/5e-bits/5e-database) is MIT licensed, Copyright (c) 2018-2020 Adrian Padua, Christopher Ward.
- The everyday-word list comes from wordfreq by Robyn Speer, CC BY-SA 4.0.

Rules Lawyer is not affiliated with or endorsed by Wizards of the Coast.
