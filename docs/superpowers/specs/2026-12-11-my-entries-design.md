# My Entries: New term…, pack browsing, overrides, and export — design

**Date:** 2026-12-11
**Status:** Approved in brainstorming, pending written-spec review
**Refines:** build order step 7 of [adding terms](2026-12-10-adding-terms-design.md#build-order). That spec still describes the behavior. This one records the decisions brainstorming added, splits step 7 into three plans, and fixes the interfaces the plans share. Where they disagree, this document wins.
**Depends on:** step 5, [corrections](../plans/2026-12-10-corrections.md), and its [follow-ups](../plans/2026-12-11-corrections-follow-ups.md), merged to `main` in `75e4879`. Step 7 builds on the strip selection, the `correction` table, `PackManager.change`, `ContentLibrary(corrections:)`, and `TranscriptBuffer.rehighlight`.

## Summary

Step 7 lets users add, edit, and share their own terms. Everything they add lives in one editable pack, **My Entries**. It ships as three plans, each usable without the next:

| Plan | Delivers |
|---|---|
| **7a. My Entries and the form** | The storage migration, the pack writer, the entry form, every "add" entry point (including **New term…** on the strip), the heard-text correction, and Settings → My Entries (add, edit, rename, delete) |
| **7b. Pack browsing and overrides** | An entry list for every pack, **Edit** on another pack's entry to save your version, the **Customized** badge, **Edit** in the reader, and deleting an override to get the original back |
| **7c. Export** | The export sheet and share sheet, and the exported file's contents |

Fill with Claude stays in step 8. The form leaves room for its button but doesn't include it.

## Decisions made in brainstorming

| Question | Decision |
|---|---|
| Base branch | Everything is based on `main`, after corrections merged. The plans are written and verified against it. |
| How to split step 7 | Three plans: 7a, 7b, and 7c, as above. |
| Where a newly imported pack goes | Directly below My Entries, above every other pack. Your versions keep winning, and imports still win over the SRD. |
| **Edit** on an entry you've already customized | Opens your existing version. There's never more than one of yours per term. |
| Display size "Automatic" for your entries | Inferred from the everyday-word list that corrections use (Zipf 5.0, 1,087 words). A one-word name on that list is a chip; anything else is a card. Chip and Card can still be picked by hand. |
| How a save reaches storage | The whole My Entries pack is rebuilt in memory, encoded with the pack writer, validated with `PackValidator`, and reinstalled. What's saved is exactly what an export would contain. |

**Decided without asking** (any of these can be overruled):

- **Saving while My Entries is turned off** still saves. The reader doesn't open, and the toast adds "My Entries is turned off, so it won't be detected."
- **Editing your own entry** confirms with "Saved Toll the Dead".
- **The body field** is a plain multi-line text editor with no Markdown preview.
- **Export** is disabled while My Entries is empty.

## Shared foundations (built in 7a)

### Storage

- **Migration `v4-my-entries`** adds `pack.isEditable` (boolean, default false). My Entries is the only row where it's true.
- **Creating My Entries:**
  - At launch, if no editable pack exists, one is created (`createMyEntriesIfNeeded()`, called after the built-in pack is installed; the migration only adds the column).
  - Its id is `local.my-entries.<uuid>`, generated once per device. Its name is "My Entries", its ruleset is `5e-2014`, and its version is 1. It starts with no entries.
  - Its priority is above every other pack.
- **Priority for imports:** a newly imported pack goes directly below the editable pack. The built-in pack still goes to the bottom on first install. Reordering is unchanged.
- **Guards:**
  - My Entries can't be deleted. It's treated like the built-in pack: Content packs offers no swipe-to-delete, and `PackStoreError.myEntries(id:)` guards storage. Saving before it exists throws `PackStoreError.noMyEntries`.
  - Importing a file whose `id` matches the editable pack is rejected: "This file is an export of your own My Entries."
- **Saving My Entries:** `PackDatabase.saveMyEntries(_ entries: [Entry])` does all of the following in one write transaction:
  1. Increments the version.
  2. Builds the `Pack` and encodes it with `PackWriter`.
  3. Validates the encoded data with `PackValidator`.
  4. Reinstalls the pack through the existing storage path, keeping its priority and enabled state.

  A validation failure throws and saves nothing.
- **Moving a term's data:** `PackDatabase.moveTermData(from: TermKey, to: TermKey)` moves corrections, the mute, and pins from one term key to another in one transaction.

### Content

- **`PackWriter.encode(_ pack: Pack) -> Data`** (in `RulesContent`) writes the published format: `format`, `schemaVersion`, and the pack and entry fields. The JSON is pretty-printed with sorted keys, and absent optional fields are left out.
- **`EntryID.make(from name: String, existing: Set<String>) -> String`** (in `RulesContent`) turns a name into a lowercase, hyphenated id: "Toll the Dead" becomes `toll-the-dead`. If that's taken, it becomes `toll-the-dead-2`, then `-3`, and so on. An id is generated once, when the entry is first saved, and never changes, even on rename.
- **Display size:** `ContentLibrary` passes `EverydayWords.english.words` to `DisplaySizeResolver`. The SRD sets a size on every entry, so only user content is affected.

## 7a. My Entries and the form

### The editor model (`LiveSession`)

The form's rules live in a model that's tested without UI.

- **`EntryDraft`** is a value type:
  - The fields are the name, an optional category, the body, the subtitle, the aliases, the display size (Automatic, Card, or Chip), and the fact rows.
  - The aliases are typed one per line.
- **`EntryEditor`** is `@Observable`. It owns the draft, a snapshot of where it started, and the `origin`: where the form came from. That's `.strip(selection)` (also used by **Treat as…** with no results), `.search(text)`, `.notFound(query)`, `.settings`, or `.editing(entry)`. 7b adds `.overriding(packID, entry)`. It answers:
  - **`canSave`:** name, category, and text are all filled in, and there's no duplicate.
  - **`duplicate`:** My Entries already has this term key, and it isn't the entry being edited. This blocks saving. The form shows "You already have Toll the Dead (spell)" with an **Edit that one** button.
  - **`otherPackNote`:** another enabled pack has this term key. It's shown as a note and doesn't block saving: "SRD 5.1 already has Grappled (condition). Yours will show first, and the SRD version stays in the switcher."
  - **`correctionOffer`:** only when the form came from the strip and the name already matches an existing term. "'grappled' already matches Grappled (condition). Did you mean to add a correction?" Its button switches to **Treat as…** for that term.
  - **`heardText`:** whether the checkbox shows, whether it's checked, and its common-word warning.
  - **`isDirty`:** anything was typed or changed since the form opened. This decides whether **Cancel** asks "Discard this entry?"
- **Fact suggestions:** choosing a category fills the empty rows with that category's labels, as listed in [the entry form](2026-12-10-adding-terms-design.md#fields). Changing the category swaps the labels, as long as the rows are still empty. Empty rows are dropped on save.
- **The heard-text checkbox** follows [the adding-terms spec](2026-12-10-adding-terms-design.md#the-heard-text-checkbox), with two additions:
  - It's hidden when `CorrectionCheck` blocks the phrase: it has no words, or it contains the wake phrase.
  - If the saved entry already matches the heard text exactly (for example, it was added as an alias), no correction is stored.

### Saving (`PackManager`)

- **`PackManager.save(_ editor: EntryEditor)`:**
  1. Saves the entry into My Entries. A new entry gets its id from `EntryID.make`; an edited one keeps its id.
  2. Stores the heard-text correction, if checked.
  3. If the name or category changed, moves the old term key's corrections, mute, and pins to the new key. This is skipped when another enabled pack still has the old term.
  4. After a move, reloads the session's in-memory preferences (`SessionModel.reloadPreferences()`), so moved mutes and pins take effect.
  5. Rebuilds the library. The strip's lines get their highlights recomputed, as they do for corrections.
- **`PackManager.deleteEntry(id:)`** removes the entry. Its corrections are kept, and they show as inactive. Mutes and pins are left alone, because they're keyed by term.
- **`PackManager.undoDelete()`** is the Undo for a delete. It puts the entry the toast holds back with its original id, unless an entry with that id or term was added since. The toast says "Deleted Toll the Dead from My Entries."

### After saving

- The term opens in the reader:
  - **From the strip:** the term is revealed in the feed as heard, the way a saved correction is, and the selection ends. The selected words take its highlight if they match.
  - **From anywhere else:** the term is opened the way a search result is.
- A toast confirms: "Added Toll the Dead to My Entries.", or "Saved Toll the Dead." after an edit.
- If My Entries is turned off, the reader doesn't open, the strip selection ends, and the toast adds "My Entries is turned off, so it won't be detected."

### The form (`AppUI`)

- A sheet with **Name**, **Category**, and **Text**. Everything else (subtitle, aliases, source, display size, and facts) sits under a collapsed **More details**.
- **Category** opens a list, and picking one goes back to the form. (A menu picker in the sheet didn't take a tapped option in the simulator's UI tests, and the system's navigation-link picker doesn't go back after a pick.) **Display size** is a segmented control.
- The duplicate message, the other-pack note, the correction offer, and the heard-text checkbox show inline above **Save**.
- While the sheet is open, listening continues and the feed stays held (`SessionModel.holdsFeed`). The idle timer doesn't resume it until the sheet closes.

### Entry points

| From | What changes | Name prefill | Category prefill |
|---|---|---|---|
| The strip's selection bar | **New term…** beside **Treat as…** | The selection, as shown in the strip | None |
| **Treat as…** with no search results | The empty state offers **New term "tol the dead"**. It closes the picker and opens the form. | The selection | None |
| A search with no results | The empty state offers **Add "toll the dead"** | The search text | None |
| The "Couldn't find" card, in the feed and the reader | An **Add** button | The query with the category word removed | From the category word, if one was said |
| Settings → Content → **My Entries** | A new row. Its list has **Add term**; tapping an entry edits it; swiping deletes it, with an Undo toast. | Empty, or the entry being edited | None, or the entry's |

- **The "Couldn't find" prefill** re-parses the stored query with `CommandParser.parseRequest`, which already strips the category word and reports the category. The name is its lowercase tokens ("toll the dead"). `TermMatcher` and `Feed` don't change.
- **The correction offer** in the form closes the form and opens **Treat as…** directly on the confirm screen for that term, using the strip selection as the phrase.
- **Toasts:** a small toast that can carry an Undo button. It's shown on the main screen and inside Settings. `MuteToast` stays as it is.
- 7b turns Settings → My Entries into the entry list for the editable pack (below), and removes the separate row.

## 7b. Pack browsing and overrides

### Content packs

- Tapping a pack's row opens its entry list. The on/off toggle stays on the row.
- My Entries is always listed, even with no entries. It can be turned off and reordered, but not deleted.

### Entry lists

- **`PackDatabase.entries(packID:)`** reads one pack's entries whether or not the pack is enabled, so turned-off packs can be browsed.
- Entries are sorted by name and show category tags.
- Search filters the list locally by name and aliases. The full-text index isn't used, because it covers enabled packs only.
- **My Entries' list** has **Add term** and **Export** (7c) in the toolbar. Tapping an entry edits it, and swiping deletes it.
- **Other packs' lists** are read-only. Each entry has an **Edit** button:
  - If My Entries already has that term key, **Edit** opens your version.
  - Otherwise it opens the form in override mode, prefilled with that pack's entry.
- **The Customized badge** shows on an entry whose term key My Entries also has. Tapping it opens your version in the form.

### Overrides

- An override is a My Entries entry with the same term key as an entry in another pack. It's saved under a newly generated id.
- In override mode, the form's note reads "Your version will show instead of SRD 5.1's. The original stays in the switcher."
- Saving an override confirms with "Saved your version of Grappled".
- **Renaming an override** changes its term key, so it becomes a new term, and the original shows again. Nothing moves, because the original pack still has the old term.
- **Deleting an override** confirms with "Removed your version of Grappled. SRD 5.1's is back." and offers Undo.

### Reader Edit

- An **Edit** button sits next to Pin and Mute.
- If My Entries has the shown term, it edits that entry, whatever the pack switcher shows.
- Otherwise it starts an override of the entry on screen.

## 7c. Export

- **Export** is in the My Entries toolbar, disabled while My Entries is empty.
- A sheet asks for a **pack name** and an **author**. Both are remembered in user defaults. The name defaults to "Shared entries".
- The file is named `<pack name>.json`, with `/` and `:` replaced by `-`. It's written to a temporary folder and offered through the share sheet (AirDrop, Files, Messages).
- **The exported pack:**
  - Its `id` is this device's My Entries id, and its `version` is My Entries' current version. A newer export imported elsewhere is an upgrade, not a duplicate.
  - Its `name` and `author` come from the sheet.
  - Its ruleset is `5e-2014`. It has no license.
  - It includes every entry, overrides too.
  - It's encoded by the same `PackWriter` that saves My Entries.
- **On another device,** the file imports as a normal, read-only pack.
- **On the same device,** importing it is rejected by the 7a guard.

## Testing

| Plan | Area | Cases |
|---|---|---|
| 7a | `RulesContent` | A `PackWriter` round-trip passes `PackValidator`. `EntryID` makes slugs, adds suffixes for taken ids, and handles names with punctuation. |
| 7a | `PackStore` | The `v4-my-entries` migration runs on a database created by `v3-corrections`. My Entries is created once. A save round-trips, and the version goes up on each save. Importing the editable pack's id is rejected. A new import lands directly below My Entries. My Entries can't be deleted. `moveTermData` moves corrections, the mute, and pins. |
| 7a | `LiveSession` | Every `EntryEditor` rule above. Fact suggestions follow the category. `PackManager` save, delete, and Undo. A rename moves term data, except when another enabled pack still has the old term. Saving with My Entries turned off. The "Couldn't find" prefill. Automatic display size uses the everyday-word list. |
| 7a | UI | In demo mode: long-press a strip word, tap **New term…**, fill the required fields, and save. The term appears in the feed, and the strip highlights it. Settings → My Entries → **Add term** saves an entry that search then finds. |
| 7b | `PackStore` | `entries(packID:)` reads a turned-off pack. |
| 7b | `LiveSession` | Saving an override makes the reader prefer it, and the switcher lists both. **Edit** on a customized entry opens your version. Reader **Edit** picks the right target. Deleting an override brings the original back. |
| 7b | UI | Content packs → SRD 5.1 → **Edit** Grappled → save. The reader shows your version, and the switcher lists both. |
| 7c | `LiveSession` | The exported file passes `PackValidator` and keeps the id and version. It imports on a fresh database as a read-only pack. On the same device, it's rejected. The file name replaces `/` and `:`. |
| 7c | UI | The export sheet opens with the remembered name. |

Each plan ends with a check on the iPad that only the owner can do, like the corrections plan.

## Plan order and verification

1. **7a** is written by applying every block to a fresh copy of `main`, building it, and running the tests, task by task. This is how the earlier plans were verified.
2. **7b** is verified the same way, on top of the verified 7a. **7c** is verified on top of 7b.
3. The plans are executed in order, and each merges to `main` before the next starts.

The [adding terms](2026-12-10-adding-terms-design.md) and [Rules Lawyer v1](2026-12-08-rules-lawyer-v1-design.md) specs link here where this document changes them: the import priority, saving through the pack writer, and the display-size word list.

## Out of scope

Out of scope for step 7, in addition to what [adding terms](2026-12-10-adding-terms-design.md#out-of-scope) already rules out:

- Fill with Claude, Settings → AI fill, and **Undo fill** (step 8).
- A Markdown preview in the form.
- Importing into My Entries, or merging an imported pack into it.
- Exporting a subset of My Entries.

## Risks and open questions

| Item | Confidence or status | How it gets resolved |
|---|---|---|
| A toggle and a tap-to-open target on the same Content packs row both work reliably | About 70% | Prototype first in 7b. If it fights, the row opens the list and the toggle moves to the top of the pack's entry list. |
| Holding the feed for as long as the form is open, without breaking the idle-resume rule | Resolved in the [7a plan](../plans/2026-12-11-my-entries.md) | `SessionModel.holdsFeed`, set while the sheet is open. Covered by a `LiveSession` test. |
| Presenting the form and toasts from inside the Settings sheet | Resolved in the [7a plan](../plans/2026-12-11-my-entries.md) | Works in the simulator, and a UI test adds an entry from Settings → My Entries |
