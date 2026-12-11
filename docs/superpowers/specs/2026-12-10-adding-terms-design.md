# Adding terms: My Entries, corrections, and Fill with Claude — design

**Date:** 2026-12-10
**Status:** Approved in brainstorming, pending written-spec review
**Changes:** [Rules Lawyer v1 design](2026-12-08-rules-lawyer-v1-design.md) ("My Entries and AI fill", "Search", "Settings", "Architecture") and [live transcript design](2026-12-09-live-transcript-design.md) ("Corrections" and the build order). Where they disagree, this document wins.

## Summary

Users can add their own terms on the device. Every added term lives in one editable pack, **My Entries**. A term can be added three ways:

1. **From scratch**, in a short form.
2. **From the live transcript strip.** Long-press and drag to select words, then choose **New term…**. The selection fills in the name. The same gesture also offers **Treat as…**, which maps a mishearing to a term that already exists (a correction).
3. **With Claude.** In the form, **Fill with Claude** fills every field for the user to review. Nothing saves until the user taps **Save**.

Any entry in any pack, the bundled SRD included, can be edited. Editing an entry from another pack saves the user's version into My Entries, where it overrides the original. My Entries can be exported as a normal pack file.

## Why

- The SRD is missing most of what a table looks up (Toll the Dead, most feats, homebrew). Importing packs covers bulk content. This covers the one missing spell and the table's house rules.
- Typing rules text is the painful part of manual entry. Claude with web search removes most of the typing, and the review step keeps a human in charge of correctness.
- The strip shows exactly when a term is missing or misheard. Acting on it right there, while the evidence is on screen, is the fastest path to a fix.
- Most strip selections will be mishearings. Offering **Treat as…** beside **New term…** keeps people from creating a duplicate "gravel" entry when they meant Grappled.

## Decisions made in brainstorming

| Question | Decision |
|---|---|
| Strip selection actions | Both **Treat as…** (correction) and **New term…**, from one gesture. Corrections are built as part of this work. |
| AI provider | Claude only, behind a provider interface. Gemini is dropped from v1. |
| Model | Haiku, the cheapest current Claude model. A future paid tier would also use Haiku or its equivalent. |
| Heard text when the name changes | A checkbox, on by default, saves the heard text as a correction. |
| Triggering the fill | An explicit **Fill with Claude** button inside the form. Never automatic. |
| Export | Included. |
| Storage | My Entries is a normal pack row in the database, rebuilt and revalidated on every save. |
| Editing other packs | Every pack can be browsed. Editing an entry from SRD or an imported pack saves an override into My Entries. |

## Privacy

- Fill with Claude sends only the name, the category if one is chosen, and the ruleset. No transcript text is ever sent, not even the line a selection came from.
- Corrections store only the chosen phrase and the term it maps to, never the surrounding transcript.
- The API key is stored in the Keychain and sent only to Anthropic's API.
- The app still never saves audio or transcripts.

## Selecting text on the strip

This replaces steps 1–3 of "Creating one from the strip" in the live transcript spec and adds a second action.

- **Long-press a word** to select it with drag handles.
  - Dragging a handle takes in neighboring words ("tol the dead"). So does tapping a word: the selection extends to it. Tapping a word inside the selection makes it the new end.
  - A handle stops at the strip's edge. Dragging past it selects up to the top or bottom visible row, not into rows scrolled out of view.
  - A selection can span finalized lines. The strip runs lines together, and the transcriber often ends a line at a pause, not at the end of a sentence. So a period is no barrier. The selected text keeps the punctuation in between ("vein. On"), and the saved phrase drops it ("vein on"). (Updated 2026-12-11: a selection used to stay within one finalized line, and tapping a word of another line cancelled it.)
  - In-progress text can't be selected. Tapping it cancels the selection.
  - Lines the user has scrolled back to are selectable.
  - The selection ends when its first line leaves the strip (after three minutes).
- **While a selection is active,** the strip stops following new text and holds its position. New words keep arriving below. The touch freezes the feed, like any touch.
- **An action bar shows as soon as a word is selected:**
  - **Treat as…** opens the term picker, as designed in the live transcript spec: suggestions, the common-word and "already matches" warnings, and the wake-phrase hard rule.
  - **New term…** opens the entry form with the name set to the selected text as it appears in the strip. (Open for the My Entries plan: a selection across lines can read "vein. On", so the plan decides whether the prefilled name drops punctuation in the middle.)
  - Tapping outside cancels, and the strip resumes following.
- **Safety nets for choosing the wrong action:**
  - When the **Treat as…** search finds nothing, its empty state offers **New term "tol the dead"**.
  - When the form's name already matches an existing term and the form came from the strip, it says "'grappled' already matches Grappled (condition). Did you mean to add a correction?" with a button that switches to **Treat as…** for that term.
- **Highlighted words:** tapping still opens the term in the reader. Long-pressing selects, so a wrong match can get a correction too (for example, "light" matched the weapon property when the spell was meant).

## The entry form

One form handles adding, editing, and overriding. It opens as a sheet over the main screen. Listening continues, and the feed stays frozen while the sheet is open.

### Fields

**Required:**
- **Name.** Prefilled from the strip selection, the search text, or the voice-command request.
- **Category.** Preselected only when there's evidence for it. For example, "Rules Lawyer, look up toll the dead spell" that finds nothing preselects Spell. Otherwise the user picks one.
- **Text.** The body, in the pack Markdown subset.

**Optional, under a collapsed "More details":**
- Subtitle
- Aliases, as a list
- Source
- Display size: Automatic (default), Card, or Chip
- **Facts:** label/value rows. A new entry starts with suggested labels for its category, and empty rows are dropped on save.

| Category | Suggested fact labels |
|---|---|
| Spell | Casting time, Range, Components, Duration |
| Weapon | Damage, Properties |
| Magic item | Rarity, Attunement |
| Others | None |

### The heard-text checkbox

- It appears only when the form came from the strip and the normalized name no longer equals the normalized selection.
- It reads **Also match what was heard: "tol the dead"** and is on by default.
- If the heard text triggers the common-word warning ("'fire' is a common word…"), the warning shows under the checkbox.
- If it's checked on save, a correction from the heard text to the new term is stored.
- The wake-phrase hard rule applies. If the heard text contains the wake phrase, the checkbox is hidden.

### Checks before saving

- **Save** is disabled until name, category, and text are filled.
- **The same term is already in My Entries:** saving is blocked. The form shows "You already have Toll the Dead (spell)" with an **Edit that one** button. A pack can't hold two entries for one term key.
- **The same term is in another enabled pack:** the form shows a note but saving isn't blocked.
  - When overriding on purpose (from **Edit**): "Your version will show instead of SRD 5.1's. The original stays in the switcher."
  - When adding: "SRD 5.1 already has Grappled (condition). Yours will show first, and the SRD version stays in the switcher." If the form came from the strip, the correction offer above also appears.

### On save

1. The entry is stored in My Entries, and the content index is rebuilt.
2. The heard-text correction is stored, if checked.
3. The term opens in the reader.
4. If the form came from the strip, the term surfaces in the feed as a heard item, and the selected words take its highlight.
5. A toast confirms: "Added Toll the Dead to My Entries" or "Saved your version of Grappled".

- An entry's `id` is generated from its name when it's first saved, with a numeric suffix if needed for uniqueness. It never changes after that, even on rename.
- **Cancel** asks "Discard this entry?" only if something was typed or filled.

## Fill with Claude

### Setup

- Settings → **AI fill** has a secure field for the Claude API key, which is stored in the Keychain, and a **Test key** button.
- A note explains the cost: each fill uses one web search plus Haiku tokens, roughly a cent or two, billed to the user's Anthropic account.
- The model is a constant in code, set to Haiku. It isn't user-selectable.

### The button

- **Fill with Claude** sits beside the name field and is enabled once the name isn't empty.
- With no key set, the button links to Settings → AI fill.
- When offline, it shows "Fill with Claude needs an internet connection."

### The request

- **Sent:** the name, the category if chosen (as a hint), and the ruleset ("D&D 5e, 2014 rules").
- One Messages API call with the web search tool enabled and structured output constrained to a fill-result schema.
- **Found:** name (official spelling), category, subtitle, facts, body, aliases, and source URLs.
- **Not found:** up to three "did you mean" names.

### While it runs

- The button shows "Filling…" with a **Cancel** option.
- The fields are locked so the result can't overwrite typing in progress.
- The request times out after 45 seconds.

### Results

**Found:**
- Every field is replaced, including the name if Claude corrects it. For example, "tol the dead" becomes "Toll the Dead", and the heard-text checkbox appears.
- Display size stays Automatic.
- A banner reads "Filled by Claude. Check it against your source before saving." The source links are listed below it and open in Safari.
- **Undo fill** restores the form as it was before the fill. For an override, that's the original pack's text.
- The result is validated with the same entry rules as packs. If it fails: "Claude's answer didn't fit the entry format. Try again, or fill it in yourself."

**Not found:**
- The form shows "Claude couldn't find a 5e (2014) rule called 'vein on'." with the suggestions as buttons.
- Tapping a suggestion sets the name and fills again.
- If a suggestion is already a term in an enabled pack, it offers **Add correction to Bane** instead.
  - The correction's phrase is the strip selection if the form came from the strip. Otherwise it's the name as typed.
  - It goes through the same guardrails as **Treat as…**.
  - Saving the correction closes the form without creating an entry, and opens Bane in the reader.

**Errors:**

| Error | Message and action |
|---|---|
| Key rejected (401/403) | "Claude rejected the API key." Link to Settings → AI fill. |
| Rate limited or overloaded (429/529) | "Claude is busy right now." **Try again**. |
| Timeout | "Claude took too long to answer." **Try again**. |
| Other network or server errors | "Couldn't reach Claude." **Try again**. |

### Preparing for a paid tier, without building it

A future paid tier may include a monthly number of AI lookups instead of a user key. To keep that cheap later:

- The prompt, the result schema, and the model choice live in one `EntryFillRequest` value, separate from transport.
- `EntryFillProvider` is the transport boundary. v1 has one implementation, `ClaudeDirectProvider`, which uses the user's key. A later server-backed provider would send the same request through a Rules Lawyer server that holds the key and counts lookups.
- The form only talks to `EntryFillProvider`, so it doesn't change when a provider is added.
- v1 has no quota logic, accounts, or server.

## Browsing and editing packs

### Settings → Content packs

- **My Entries is always listed,** even with no entries. It's created on first launch, with an id generated once per device (`local.my-entries.<uuid>`).
- It can be disabled and reordered but not deleted. It starts above every other pack, so user versions win.
- **Tapping any pack opens its entry list,** searchable and sorted by name, with category tags.

### The My Entries list

- **Add term** opens an empty form.
- Tapping an entry opens it in the form for editing.
- Swiping deletes, with an "Undo" toast.
- **Export** is in the toolbar.

### Other packs' lists (SRD and imported)

- Read-only. Each entry has an **Edit** button that opens the form prefilled with that entry. Saving creates an override in My Entries under the same term key.
- An overridden entry shows a **Customized** badge. Tapping it opens the user's version.

### The reader

- The reader gets an **Edit** button next to Pin and Mute.
  - If the shown entry is from My Entries, it edits that entry.
  - Otherwise it starts an override.

### Deleting

- **Deleting an override** brings the original back: "Removed your version of Grappled. SRD 5.1's is back. Undo."
- **Deleting a plain entry** keeps its corrections, which show as inactive per the existing rule. Mutes and pins stay, because they're keyed by term.

### Renaming or recategorizing

- Changing the name or category changes the term key.
- Corrections, the mute, and pins on the old key move to the new key, unless another enabled pack still has the old term.

### Export

- A sheet asks for a pack name and author. Both are remembered, and the name defaults to "Shared entries".
- The file goes to the share sheet (AirDrop, Files, Messages) as `<name>.json`.
- The exported pack keeps this device's My Entries id. Its `version` is a counter that goes up on every My Entries save, so re-importing a newer export elsewhere is an upgrade rather than a duplicate.
- Its ruleset is the table's ruleset (`5e-2014`). Overrides are included.
- **On another device,** the file imports as a normal, read-only pack.
- **On the same device,** importing it is rejected: "This file is an export of your own My Entries."

## Storage

Each build step adds its own migration to `PackDatabase`: `v3-corrections` (step 5) creates the `correction` table, and My Entries (step 7) adds `pack.isEditable`.

- **`pack.isEditable`** (boolean, default false). My Entries is the only row where it's true.
  - Every change to My Entries builds the whole `Pack` in memory, encodes it with the pack writer, validates the result with `PackValidator`, and reinstalls it through the existing storage path.
  - Imports whose `id` matches the editable pack are rejected.
  - A newly imported pack goes directly below My Entries, so user versions keep winning. (Updated 2026-12-11; see [My Entries](2026-12-11-my-entries-design.md#storage).)
- **`correction` table:** `phrase` (normalized), `category`, `normalizedName`, and `createdAt` (seconds since the reference date, so dates round-trip exactly). The primary key is (`phrase`, `category`, `normalizedName`).

## Matching changes

- `MatchableTerm` gains **exact-only phrases**. They are matched exactly, never used as fuzzy targets, and never given derivatives.
- `ContentLibrary` takes the corrections along with the packs. A correction whose term isn't in any enabled pack is skipped, which makes it inactive.
- Voice commands resolve corrections ("Rules Lawyer, gravel" → Grappled).
- After any content change, the lines still in the transcript buffer have their highlights recomputed against the new index. This is how saved words light up in the strip. Detections are not re-run, so nothing re-enters the feed except the item added on save.

## Architecture

| Package | Change |
|---|---|
| `RulesContent` | A pack writer that encodes a `Pack` in the published format (`format`, `schemaVersion`, …). Entry id generation from a name. |
| `TermMatcher` | Exact-only phrases on `MatchableTerm`, used by corrections and by voice commands. |
| `PackStore` | The migration. My Entries create, read, and save (validate, then reinstall). The import guard. Correction add, delete, and list. Moving corrections, mutes, and pins to a new key. |
| `LiveSession` | An entry editor model: the draft, prefill source, required fields, collision rules, the heard-text checkbox, fill state, and Undo fill. Strip selection state. `ContentLibrary` with corrections. Re-highlighting the buffer on content change. |
| `AIFill` (new) | `EntryFillRequest` (prompt, schema, Haiku model id), the `EntryFillProvider` protocol, `ClaudeDirectProvider` (URLSession, Messages API, web search tool), `FillResult` (found with a draft and sources, or not found with suggestions), and Keychain key storage. Depends only on `RulesContent`. |
| `AppUI` | The strip long-press selection and action bar, the term picker, the entry form, pack entry lists, the My Entries list, the export sheet, and Settings → AI fill and Corrections. Add buttons on an empty search and on the "Couldn't find" card. Edit in the reader. |

### New entry points into the form

| From | Name prefill | Category prefill |
|---|---|---|
| Strip **New term…** | The selection | None |
| A search that finds nothing: "Add 'toll the dead'" | The search text | None |
| The "Couldn't find" card after a voice command misses | The request, minus the category word | From the category word, if one was said |
| **Treat as…** with no results | The selection | None |
| Settings → My Entries → **Add term** | Empty | None |
| **Edit** in a pack list or the reader | The entry | The entry |

## Testing

- **Matcher:** the corrections cases from the live transcript spec.
  - "gravel" maps to Grappled.
  - "grovel" doesn't match.
  - Muting Grappled silences "gravel".
  - "Rules Lawyer, gravel" resolves to Grappled.
  - Corrections get no derivatives.
- **PackStore:**
  - Each migration runs on a database created by the schema before it.
  - A My Entries save round-trips.
  - Importing a file with the editable pack's id is rejected.
  - Corrections are unique.
  - A rename moves corrections, mutes, and pins, except when another pack still has the old term.
- **Entry editor model:**
  - Required fields.
  - A duplicate within My Entries is blocked; another pack's term only produces a note.
  - The heard-text checkbox shows only when the name differs from the selection.
  - Ids are stable across renames.
  - Undo fill restores the previous draft, including an override's original text.
- **AIFill:**
  - A golden test of the exact request body. It proves only the name, category, and ruleset are sent, and that the model is Haiku.
  - Recorded responses for found, not found, a malformed answer, 401, 429, and timeout, using a stubbed `URLProtocol`.
  - No live API calls in tests. One manual check with a real key before release.
- **Export:**
  - The exported file passes `PackValidator`.
  - The version goes up on each save.
  - It imports on a fresh database as a read-only pack.
- **UI test:** in demo mode, long-press a strip word, tap **New term…**, fill the required fields, save, and the term appears in the feed.

## Build order

This replaces steps 5, 7, and 8 of the build order in the live transcript spec. Step 6 (Settings and the muted-terms manager) is unchanged and independent.

5. **Corrections:** strip selection with **Treat as…**, the term picker, exact-only matching, the correction table, and Settings → Corrections.
7. **My Entries,** refined and split into plans 7a, 7b, and 7c by [My Entries](2026-12-11-my-entries-design.md):
   - The storage migration and the entry form.
   - **New term…** and the other entry points.
   - Pack browsing and overrides.
   - Reader **Edit**.
   - The heard-text correction.
   - Export.
8. **Fill with Claude:** `AIFill`, Settings → AI fill, and the form button.

Each step is its own implementation plan and is usable without the next. Corrections come first because the selection gesture and exact-only matching are shared foundations.

## Out of scope

- Gemini or any provider besides Claude.
- A paid tier, quotas, accounts, or a server.
- Sending transcript context to Claude.
- Editing imported or SRD entries in place, deleting entries from them, or adding entries to them.
- Exporting corrections, or adding corrections by hand in Settings.
- Filling automatically when the form opens.
- Bulk AI fill, such as filling many terms at once.

## Risks and open questions

| Item | Confidence or status | How it gets resolved |
|---|---|---|
| Haiku supports the web search tool and structured output together | Believed true; unverified as of this date | Check the current Claude API docs before the Fill with Claude plan |
| Haiku's quality is enough for rules lookups when grounded by web search | About 75% | Manual check on a sample of 10 terms (spells, feats, items) before release |
| Cost per fill is about a cent or two | About 60% | Check current web search and Haiku pricing before writing the Settings note |
| AI fill of published rules text in a public App Store build | About 60% acceptable with the user's own key and user-initiated requests (unchanged from the main spec) | Review before going public |
| A custom long-press selection over the strip's word views works smoothly next to scrolling | About 70% | Prototype first in the corrections plan |
