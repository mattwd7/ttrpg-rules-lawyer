# Rules Lawyer v1 — Design

**Status:** Approved in brainstorming, pending written-spec review
**Date:** 2026-12-08
**Supersedes:** working name "D&D Session Pro" from [`ai/dnd-session-pro-problem-solution.md`](../../../ai/dnd-session-pro-problem-solution.md)

## Summary

Rules Lawyer is a native iPad app that sits in the middle of a 5E table, listens to the session, and surfaces rules references for terms it hears, such as conditions, spells, actions, items, and feats. It does this without anyone touching it. When someone needs a reference, they pick up the iPad, find the term in a compact list, and read the full reference aloud. Players can also ask explicitly: "Rules Lawyer, look up the Light spell."

v1 ships the free SRD 5.1 content (2014 rules). Users can add anything else themselves, either by importing JSON content packs or by creating entries in the app, optionally filled in by an AI provider using the user's own API key. Speech recognition runs entirely on the device. The network is used only for the optional AI fill.

## Problem

Rules lookups during play (phone, browser, Google) interrupt the game's flow, especially in combat. The goal is to get the right reference in front of the table with as few interruptions as possible. At this table, almost no one brings a book, and a player physically picks up the device and reads the reference aloud.

## Key decisions

| Decision | Choice |
|---|---|
| App Store name | **TTRPG Rules Lawyer** (18 characters; the App Store limit is 30). Broad enough for other game systems later. |
| App Store subtitle | **Live 5E Rules Reference**, naming the only system v1 supports so 5E players can find it and other players aren't misled. Revisit when a second system ships. |
| Home screen name | **Rules Lawyer** |
| Distribution | Undecided (personal first, possibly public later). Designed to be public-ready from day one. |
| Ruleset in v1 | 5E 2014 rules, SRD 5.1 (CC-BY-4.0). This is an in-app default (the `ruleset` value `5e-2014`), not part of the branding. |
| Platform | iPad only, iPadOS 26+, SwiftUI, Swift 6 |
| Detection model | Always-on listening; every detected term surfaces; users mute noisy terms |
| Explicit requests | Voice command "Rules Lawyer, …", detected in the app's own transcript (not Siri) |
| Main layout | List + reader (compact list of heard terms on the left, large reading pane on the right) |
| Extensibility | Everything is a content pack: bundled SRD, imported packs, and My Entries |
| Non-SRD content | Supplied by users through pack import or in-app entries (AI fill optional) |
| Storage | SQLite via GRDB with FTS5 full-text search |
| Audio and transcript | The app never saves audio or transcripts; the transcript is kept only in memory, about the last 3 minutes of speech ([listening responsiveness](2026-12-10-listening-responsiveness-design.md)) |

## Naming and legal constraints

- The name and branding never use "D&D," "Dungeons & Dragons," or Wizards of the Coast trademarks or logos. Descriptions may say "compatible with fifth edition" or "5E compatible," as the SRD license permits.
- The app bundles only SRD 5.1 content and includes the required CC-BY-4.0 attribution statement.
- The app never hosts, links to, curates, or recommends third-party packs. Users are responsible for what they import.
- Each pack's own license and attribution text is shown on the Attributions & licenses screen.
- **Added 2026-12-10:** the screen also credits the everyday-word list used by correction warnings: wordfreq by Robyn Speer, CC BY-SA 4.0. See [corrections](2026-12-09-live-transcript-design.md#creating-one-from-the-strip).
- Pre-public review items are listed under Risks and open questions.

## Scope

### In v1

**Reference content (bundled SRD 5.1 pack)**

- Conditions (all)
- Spells (all SRD 5.1 spells)
- Actions (Attack, Cast a Spell, Dash, Disengage, Dodge, Help, Hide, Ready, Search, Use an Object, plus grapple and shove)
- Core rules, about 20 to 30 curated entries. Examples: concentration, cover, opportunity attacks, grappling, death saving throws, advantage and disadvantage, surprise, two-weapon fighting, falling, jumping, and short and long rests.
- Class features and species traits: a curated subset with distinctive names (for example Rage, Divine Smite, Sneak Attack, Wild Shape, Action Surge, Cunning Action, Bardic Inspiration, Channel Divinity, Lay on Hands, Stonecunning)
- Weapons (the full SRD weapon table), weapon properties, and armor
- Magic items (all SRD 5.1 magic items)
- Feats (SRD 5.1 contains only Grappler; users add the rest through packs)

**Features**

- Always-on listening with on-device transcription
- A live transcript strip with matched terms highlighted, and a label naming the transcription engine (see the [live transcript spec](2026-12-09-live-transcript-design.md))
- Corrections: long-press misheard words in the strip to map them to a term (same spec)
- Automatic detection and a feed of heard terms, shown in the list + reader layout
- The "Rules Lawyer, …" voice command
- Pin and mute from the feed, with undo
- A muted-terms manager
- Manual search across all enabled packs, including muted terms
- Content packs: import, enable or disable, set priority, delete
- My Entries: a minimal in-app form, an optional AI fill, and export as a pack
- Settings and an Attributions & licenses screen
- Standard iPad sizes in both landscape and portrait

### Explicitly out of v1

- iPhone and other device sizes
- Monsters and stat blocks, and any DM-only mode
- A 2024 rules (SRD 5.2.1) pack
- Saved transcripts and session recaps
- Reading cards aloud
- Automatic mute suggestions
- AI structuring of pasted text
- Natural-language rules questions ("can I grapple while prone?")
- iCloud sync of entries, mutes, and pins
- Any pack directory or marketplace
- Category-level detection toggles (per-term mute covers v1)

### Future versions (provisional)

- **v2:** read-aloud ("Rules Lawyer, read it"), mute suggestions, category-level toggles, natural-language questions via an LLM, AI structuring of pasted text, iCloud sync.
- **v3:** opt-in transcript saving and session recaps (on-device Foundation Models, summarized in chunks), a 2024 rules pack with per-session ruleset choice, iPhone layout, and a DM mode with monsters.

The design keeps these cheap to add later:
- Categories and rulesets are data.
- The transcription engine sits behind a protocol.
- The transcript buffer can later be persisted without changing the pipeline.
- Mute and pin storage is keyed so per-table profiles can be added later.

## Content model and packs

Every source of reference content is a **pack**, and every pack uses one format:

| Pack | Origin | Editable |
|---|---|---|
| SRD 5.1 | Bundled with the app and loaded through the same importer as user packs | No |
| Imported packs | JSON files from the Files app, AirDrop, or the share sheet ("Open in Rules Lawyer") | No (replaced by re-importing) |
| My Entries | Created in the app | Yes; can be exported as a pack |

### Pack file format

A pack is a single JSON file. The app recognizes a pack by its top-level `format` field. The schema is published in the repo as JSON Schema at `schema/pack.schema.json`, together with an example pack.

```json
{
  "format": "rules-lawyer-pack",
  "schemaVersion": 1,
  "id": "com.example.homebrew-feats",
  "name": "Homebrew Feats",
  "author": "Example Author",
  "version": 3,
  "ruleset": "5e-2014",
  "license": "Attribution text shown on the Attributions & licenses screen",
  "entries": [
    {
      "id": "toll-the-dead",
      "name": "Toll the Dead",
      "category": "spell",
      "subtitle": "Necromancy cantrip",
      "aliases": ["tolling the dead"],
      "displaySize": "card",
      "facts": [
        { "label": "Casting time", "value": "1 action" },
        { "label": "Range", "value": "60 feet" }
      ],
      "body": "Markdown body text…",
      "source": "Optional citation or URL"
    }
  ]
}
```

**Entry fields**

| Field | Required | Notes |
|---|---|---|
| `id` | Yes | Unique within the pack and stable across versions |
| `name` | Yes | Display name; also a match phrase |
| `category` | Yes | One of `condition`, `spell`, `action`, `rule`, `classFeature`, `speciesTrait`, `weapon`, `weaponProperty`, `armor`, `magicItem`, `feat`, `other` |
| `body` | Yes | Markdown subset: paragraphs, bold, italic, bulleted and numbered lists, simple tables |
| `subtitle` | No | Short descriptor shown with the category tag, such as "3rd-level evocation" or "Uncommon, requires attunement" |
| `aliases` | No | Extra match phrases: derivative forms ("blinded"), common spoken names ("Melf's Acid Arrow") |
| `displaySize` | No | `card` or `chip`. When omitted, it is inferred: a single-word name found in a bundled everyday-English word list is a `chip`; anything else is a `card`. The bundled SRD pack sets `displaySize` explicitly on every entry (for example, all conditions are `card` even though "stunned" is an everyday word), so inference only applies to user content. (Decided 2026-12-11: inference uses the same everyday-word list as the correction warnings, Zipf 5.0. Words like "dash" stay cards unless the user picks Chip. See [My Entries](2026-12-11-my-entries-design.md#content).) |
| `facts` | No | An ordered list of label/value pairs shown at the top of the reader. Values should be what gets read aloud first: casting time, range, save, damage, rarity, and so on. |
| `source` | No | A citation or URL, shown at the bottom of the reader |

**Pack fields**

In v1, `ruleset` is either `5e-2014` or `any`; later versions add values such as `5e-2024`. A pack whose ruleset doesn't match the table's ruleset still imports, but starts disabled and shows a notice.

### Import, update, and priority

- **Validation:** a pack is validated against the schema on import. If anything is invalid, the whole pack is rejected, and the user sees a list of errors identified by entry `id` and field. Packs are never partially imported.
- **Updates:** importing a pack with the same `id` and a higher `version` replaces the old one. Importing the same or a lower version asks the user before replacing.
- **Pack management:** packs can be enabled, disabled, reordered by dragging to set priority, and deleted. The SRD pack can be disabled but not deleted.
- **Name collisions:** when entries in different enabled packs share a category and normalized name, they become one feed item. The reader shows the highest-priority pack's version first, with a switcher to see the others. This lets homebrew override SRD text.

### Normalization and keys

- **Normalized name:** lowercased, diacritics folded, punctuation removed (apostrophes dropped, hyphens turned into spaces), whitespace collapsed.
- **Term key:** `(category, normalized name)`. Mutes and pins use the term key, so they survive pack updates, overrides, and re-imports. The Light spell and the Light weapon property stay distinct.

### My Entries and AI fill

**Superseded on 2026-12-10** by [adding terms](2026-12-10-adding-terms-design.md). The main changes are Claude only (Haiku), a Fill with Claude button inside the form, adding from the transcript strip, and editing any pack's entries as overrides in My Entries.

- **The quick-add form** has three required fields (name, category, text). Aliases, subtitle, facts, and source are optional.
  - Simple derivative forms ("-s," "-ed," "-ing") are generated automatically for single-word names.
- **Entry points into the form:**
  - **Add manually** or **Fill with AI** from any search miss, with the name pre-filled.
  - The "Couldn't find" card that appears after a voice command misses.
  - Settings → Content packs → My Entries.
- **Fill with AI** sends only the term name and the table's ruleset (for example, "D&D 5e, 2014 rules") to the configured provider.
  - The request enables the provider's web search or grounding feature and asks for output matching the pack entry schema.
  - The response goes through the same validator as packs, then fills in the form. Nothing is saved automatically.
- **The review form** shows a banner: "AI-generated. Check this against your source before saving." It also lists the source links the provider used.
- **Providers:** Claude and Gemini, both behind an `EntryFillProvider` protocol. The user supplies an API key, which is stored in the Keychain. If schedule pressure requires it, v1 may ship with one provider.
- **No backend:** there is no server of our own and no accounts.
- **Export:** My Entries can be exported as a pack to share with another table.

## Listening and detection

### Audio and transcription

- `AVAudioEngine` captures microphone input. The app uses the background `audio` mode, so listening continues while the screen is locked or the app is in Split View or Slide Over. The idle timer is disabled while listening.
- External microphones (USB-C, Bluetooth) work automatically as audio input routes.
- Transcription goes through a `TranscriptionEngine` protocol.
  - The primary implementation is `SpeechAnalyzer` + `SpeechTranscriber` (on-device, built for long-form and distant audio).
  - The fallback is `DictationTranscriber` when `SpeechTranscriber` isn't available on the device.
  - A Whisper-based implementation is the contingency if phase 0 fails (see Testing).
- On first run, the speech model downloads through `AssetInventory`. After that, transcription works fully offline.
- v1 matches against **finalized** transcript segments, and also against in-progress text once its words have settled for 1 second. Apple Dictation can go 60 seconds without finalizing during nonstop talk; see [listening responsiveness](2026-12-10-listening-responsiveness-design.md).
- Only about the last 3 minutes of finalized text is kept in memory, counted from the newest line. No audio or transcript is ever written to disk, and there is no recording mode, not even for testing. Evaluation recordings are made outside the app (see Phase 0).

### Session lifecycle

- **Starting:** listening starts when the user taps **Start listening** on the main screen. It never starts automatically when the app launches.
- **Pause and resume:** the top bar has Pause/Resume.
- **Clearing:** **Clear feed** removes everything except pinned items.
- **Persistence:** the feed lives in memory for the app's lifetime. Pins and mutes are persisted.

### Matching

1. **Building the index.** The index includes every name and alias, with generated derivatives, from all enabled packs. It is rebuilt when packs change. Mutes are applied after matching, so the full index stays intact for search and voice commands.
2. **Matching a segment.** Each finalized segment is normalized and matched against a token trie. Overlapping matches resolve to the longest phrase, so "Mass Cure Wounds" beats "Cure Wounds."
3. **Sound-alike matching.** Phonetic matching (Double Metaphone) catches transcription errors. Ambient matching applies it only to entries displayed as `card`. Voice commands apply it to any entry.
4. **Ambiguous words.** If one spoken phrase matches several terms (for example, the Light spell and the Light weapon property), they form one feed item listing every matching category. The reader shows a switcher.
5. **Muted terms.** Muted term keys are dropped from ambient detection.
6. **Repeat mentions.** Hearing a term that's already in the feed moves it to the top immediately and increments its heard count. There is no cooldown, so the most recently mentioned term is always first. If the feed is frozen, the move waits in the "N new" queue and applies when the feed resumes.

### Voice command

- **Wake phrase.** The app looks for "Rules Lawyer" in finalized segments. It also accepts a curated list of common mishearings (for example "rules liar" and "rule slayer"); phase 0 finalizes the list. The voice command can be turned off in Settings.
- **The request** is the rest of the same segment after the wake phrase. If that's empty, the request is the next finalized segment, as long as it arrives within 4 seconds.
- **Parsing.** Filler phrases are stripped ("look up," "show me," "pull up," "what is," "what does," "what's," "the"). Category words ("spell," "condition," "action," "feat," "item," "weapon," "property," "rule") narrow the search to that category.
- **Resolution.** The request is matched against the full index, including muted terms, with sound-alike matching on.
  - **If a term is found:** a full feed item appears at the top, highlighted gold and labeled "asked." It opens in the reader **even if the feed is frozen**. A short chime plays (the chime can be turned off). A muted term appears this one time and stays muted for ambient detection.
  - **If no term is found:** a "Couldn't find '…'" item appears, with **Add manually** and **Fill with AI** actions. Fill with AI requires an internet connection.
  - **If the wake phrase is followed by nothing usable:** nothing happens. This keeps casual uses like "don't be such a rules lawyer" harmless.

## Interface

### Main screen: list + reader

**Top bar:** the app name, a listening indicator, a search field, and settings. The indicator has three states:
- Green: listening.
- Gold: listening, with the feed held.
- Red: a problem, with a tap-for-details message.

**Left column (about 36% of the width): the heard list**
- Pinned items come first, in the order they were pinned.
- Heard items follow, newest first.
- A `card` row shows the category tag, name, and relative time.
- `chip` items appear as dimmed rows. Consecutive chips that surface within the same minute group into one row ("Help · Dagger · Ready"); tapping a name opens that term.

**Right pane: the reader**
- Shows the category tag and subtitle, the name in large type, the facts grid, and the body text, with Pin and Mute buttons.
- Lists "Also heard as" links for ambiguous matches and the pack switcher for name collisions, plus the source when the entry has one.
- Body text supports Dynamic Type.
- When the feed isn't frozen, the reader shows the newest `card` item automatically. Chip items never take over the reader; they open only when tapped.

**Bottom: the live transcript strip**
- Three lines (collapsible to one) of what the app hears, with matched terms highlighted and the transcription engine named in a small label. Full behavior is in the [live transcript spec](2026-12-09-live-transcript-design.md).
- The strip never freezes, even when the feed is held.

**Freeze and resume**
- Any touch on the main screen freezes the feed.
- New detections queue behind an "↑ N new" button.
- The feed resumes after a period with no touch (20 seconds by default, adjustable in Settings) or when "N new" is tapped.
- Voice-command results always break through a freeze.

**Layout and appearance**
- Dark theme by default. Large touch targets, designed for someone holding the iPad at arm's length, not for reading across the table.
- Portrait keeps the list and reader side by side, with a narrower list.

### Feed actions

- **Swiping a row or long-pressing it** offers Pin and Mute. The reader has the same buttons.
- **Muting** shows a toast ("Muted Help (action) for automatic detection. Undo") for 5 seconds.

### Search

- The search field is always present. It uses full-text search across all enabled packs, including muted terms, which show a "muted" badge.
- A search miss offers **Fill with AI** and **Add manually**, with the name pre-filled.

### Settings

- **Listening:** the voice command toggle, the chime toggle, the resume-after-idle duration, the Show live transcript toggle, and the transcription engine, locale, and input device (read-only)
- **Content:** ruleset (5e 2014), Content packs (import, enable or disable, reorder, delete, export My Entries), Muted terms (searchable, swipe to unmute), Corrections (searchable, swipe to delete)
- **AI fill:** provider and API key
- **About:** Attributions & licenses

## Architecture

The app is split into local Swift packages, each with a single job:

| Package | Kind | Responsibility |
|---|---|---|
| `RulesContent` | Pure Swift | Pack and entry models (Codable), schema validation, normalization (with token ranges in the original text), term keys, collision and priority resolution |
| `TermMatcher` | Pure Swift | Index construction, derivative generation, trie matching, phonetic matching, wake-phrase detection and request parsing, mute filtering, correction phrases → `ProcessedSegment` (detections plus highlight ranges) |
| `Feed` | Pure Swift | Feed state: ordering and repeat mentions, pins, freeze and resume, "N new" queue, grouping chips into rows. `TranscriptBuffer` for the live strip. Takes an injectable clock. |
| `Listening` | Apple frameworks | Audio session and engine, the `TranscriptionEngine` protocol and its implementations, streams of volatile and finalized text, engine name and input route, interruption and route handling |
| `PackStore` | GRDB / SQLite | Persists packs, entries, mutes, pins, corrections, and settings; FTS5 search; imports through `RulesContent` validation |
| `AIFill` | Network | The `EntryFillProvider` protocol and the Claude and Gemini implementations, Keychain access, schema-constrained requests |
| App target | SwiftUI | Views and wiring |

**Data flow during a session:**

1. The microphone feeds `TranscriptionEngine`.
2. `TranscriptionEngine` produces volatile text, which goes straight to the transcript buffer for display, and finalized segments.
3. `TermMatcher` turns each finalized segment into a `ProcessedSegment` (detections plus highlights), using the index built from `PackStore`, the current mutes, and corrections.
4. `Feed` applies the detections to its state, and the transcript buffer stores the segment.
5. The SwiftUI views render that state.

**Tools outside the app:**
- `tools/srd-converter`
  - Converts SRD 5.1 source data into the pack format. Source: the community `5e-bits/5e-database` (MIT), pinned to one commit; the SRD 5.1 text itself is CC-BY-4.0.
  - Then merges a hand-curated **overlay** file (aliases, display sizes, spoken names, the curated feature and core-rules selections), so regenerating never overwrites curation.
  - The output is the bundled `content/srd-5.1.json` pack, which is committed.
- `tools/eval-harness`: a macOS command-line tool that runs recorded audio through the real `SpeechTranscriber` and `TermMatcher` and scores the results against hand-labeled terms. It's used for phase 0 and afterward as a regression benchmark.

## Error handling

| Situation | Behavior |
|---|---|
| Microphone permission denied | Explain why the app needs it, with a link to Settings; listening stays off |
| Speech model not installed and the device is offline | A blocking explanation with Retry; search still works |
| `SpeechTranscriber` unavailable on the device | Fall back to `DictationTranscriber` automatically |
| Audio interruption (call, FaceTime, Siri) | Pause, then resume automatically when the interruption ends |
| Audio route change (AirPods connect, USB mic plugged in) | Restart the audio engine on the new route |
| Transcription engine error | Restart automatically with increasing delays; the indicator turns red after repeated failures |
| Battery below 20% while not charging | A non-blocking banner suggesting the iPad be plugged in |
| Thermal state serious or critical | A banner, and listening pauses if the state is critical |
| Pack import invalid | Reject the whole pack and list errors by entry and field |
| AI fill failure (no network, bad key, invalid response) | An inline error in the form, which stays editable for manual entry |

**Privacy:**
- Microphone and speech-recognition usage descriptions explain the on-device processing.
- A privacy manifest is included.
- The only data that ever leaves the device is a term name and ruleset during AI fill, sent to the provider the user configured.

## Testing

Development is test-first. Tests check observable behavior using real objects; test doubles only control inputs.

- **`TermMatcher` golden fixtures:** pairs of transcript lines and expected detections. Examples:
  - "she's blinded" produces Blinded.
  - "Mass Cure Wounds" produces only Mass Cure Wounds.
  - "Rules Lawyer, look up the Light spell" produces the Light spell (command).
  - "don't be such a rules lawyer" produces nothing.
  - Muted terms are excluded from ambient detection but still appear for commands.
- **`RulesContent`:** valid and invalid fixture packs, checked against the exact expected errors. Tests also cover normalization, term keys, and collision priority.
- **`Feed`:** a controllable clock drives freezing, idle resume, repeat mentions moving to the top (including while frozen), pins, the "N new" queue, command breakthrough, and chip grouping.
- **`PackStore`:** a real in-memory SQLite database. Tests cover import, replacing an older version, enable and disable, priority, FTS search, and mute and pin persistence across a pack update.
- **`AIFill`:** a local stub HTTP server returns canned provider responses. The real decoding and validation are tested, along with error mapping.
- **End-to-end pipeline:** a fake `TranscriptionEngine` replays a recorded-session transcript through the real `TermMatcher`, `Feed`, and `PackStore`.
- **UI:** a small set of XCUITest smoke tests (start listening with the fake engine, search, mute and undo, import a pack), plus a manual playtest checklist for each release.

## Phase 0: speech recognition test (before any UI work)

1. With the table's consent, record about one hour of a real session on the iPad lying in the middle of the table, using a separate recording app such as Voice Memos (never Rules Lawyer itself). The recording is used only for evaluation. It may be kept on the evaluator's computer for re-scoring, in the git-ignored `tools/eval-harness/recordings/`, and is never committed.
2. Hand-label every term mentioned in a 15-minute sample.
3. Run the recording through `tools/eval-harness` with `SpeechTranscriber`.
4. Measure:
   - How many distinctively named (card) terms are caught, and how many false alarms there are
   - How many chip-term detections occur
   - How often the wake phrase is recognized, and how it gets misheard
   - The delay before text is finalized
   - Battery drain and thermal state over one hour on the iPad
5. **To pass:** at least 80% of card terms caught, and the wake phrase recognized at least 90% of the time.
6. **If it fails, try these in order:**
   1. A USB-C conference microphone
   2. `DictationTranscriber` with the far-field hint and up to 100 contextual strings
   3. A Whisper-based engine

   Re-measure after each.

## Delivery phases (input to the implementation plan)

**Superseded on 2026-12-09.** The build order and the game-day line are now in the [live transcript spec](2026-12-09-live-transcript-design.md#build-order-and-game-day-line). In short:
0. Speech test (done)
1. Core logic plus the SRD converter
2. Listening and the live transcript strip
3. Main screen
4. Pack import and search (the game-day line falls here)
5. Corrections
6. Settings and the muted-terms manager
7. My Entries
8. AI fill
9. Polish

## Risks and open questions

| Item | Confidence or status | How it gets resolved |
|---|---|---|
| Built-in iPad microphone accuracy at a real table | About 65% it passes without an external mic; about 85% with one | Phase 0 |
| Which iPad models support `SpeechTranscriber` | Apple doesn't publish a list. Reports tie it to the Neural Engine: 8-core chips are unsupported, 16-core chips work. Verified on the owner's iPad (9th gen, A13, iPadOS 26.7.3): `SpeechTranscriber.isAvailable` is false, so it runs Apple Dictation. | Resolved for this iPad. Other devices: check `isAvailable` at runtime; the Dictation fallback handles the rest |
| Whether `SpeechTranscriber` supports custom vocabulary on current iPadOS | Not supported as of iPadOS 26 docs; iPadOS 27 changes unverified | Recheck docs before phase 2 |
| Shipping non-SRD spoken names (for example "Melf's") as hidden aliases | About 70% acceptable for public release | Review before going public; remove from the bundled overlay if needed |
| AI fill fetching published rules text in a public App Store build | About 60% acceptable with the user's own key and user-initiated requests | Review before going public |
| "TTRPG Rules Lawyer" name availability on the App Store | About 75% available (more distinctive than "Rules Lawyer") | Reserve the name in App Store Connect early |
| License of the `5e-database` source data | Resolved: MIT for the data project; the SRD 5.1 text is CC-BY-4.0 | Attribution is in the pack's `license` field |
| Provider APIs for structured output and web search | Believed available on both; details unverified as of this date | Recheck before phase 7 |
