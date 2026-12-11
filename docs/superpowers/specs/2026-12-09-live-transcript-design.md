# Live Transcript and Corrections — Design

**Status:** Approved in brainstorming, pending written-spec review
**Date:** 2026-12-09
**Extends:** [`2026-12-08-rules-lawyer-v1-design.md`](2026-12-08-rules-lawyer-v1-design.md) (the main spec). Where they differ, this document wins.
**Evidence:** [`docs/phase0-results.md`](../../phase0-results.md)

## Summary

The main screen gets a **live transcript strip** along the bottom. It shows what the app hears, as it hears it, with matched terms highlighted. It does three jobs:

1. **Debugging at the table.** Seeing "I cast vein on the rug" with nothing highlighted shows that a Bane miss was a transcription problem, not a matching bug.
2. **Proof of life.** Moving words tell the table that the app is listening and working, even from too far away to read them.
3. **A home for corrections.** Later, a long-press on misheard words ("gravel") can map them to the intended term (Grappled), so the same mishearing works next time.

The strip and a small transcription-engine label are in the game-day build. Corrections are designed here and built right after the game-day must-haves.

## Why

Phase 0 measured 76% card recall at baseline (80% only with aliases chosen in-sample). The misses cluster on rare single-word names (Bane heard as "vein on," "bain," "the main") and on everyday-word mishearings ("gravel" for Grappled). The owner chose to proceed and test at a real table. The strip makes that test readable as it happens, and corrections let each table fix its own recurring mishearings.

## Privacy (unchanged)

- The app never saves audio or transcripts. The strip reads the in-memory transcript buffer (about the last 3 minutes of speech; see [listening responsiveness](2026-12-10-listening-responsiveness-design.md)) and nothing else. There is no recording or export mode.
- Corrections store only the chosen phrase and the term it maps to, never the surrounding transcript.

## Live transcript strip (game-day build)

### Layout

- A full-width strip along the bottom of the main screen, below the list and the reader (option A from the mockups).
- **Expanded (default):** three lines. **Collapsed:** one line, using a drag handle on the strip's top edge. The app remembers the state.
- Settings → Listening → **Show live transcript** (on by default) hides the strip completely, for tables that find seeing their words uncomfortable. When it's hidden, the reader takes the space back.
- The newest text is always on the last line. Older finalized lines scroll up and fade. The strip scrolls back through the whole buffer; see [listening responsiveness](2026-12-10-listening-responsiveness-design.md).

### Content

- **Finalized text** comes from the same finalized segments the matcher uses, in transcription order.
- **In-progress text** (the transcriber's volatile results) appears as the last line, dimmed and italic, with a caret. Its settled words are matched early; see [listening responsiveness](2026-12-10-listening-responsiveness-design.md). A volatile line is replaced as it updates and removed once its finalized text arrives.

### Highlights

Each finalized line is drawn with highlights over the exact characters the transcriber produced:

| Highlight | Style | When |
|---|---|---|
| Card match | Bright text, solid underline in the term's category color | An ambient match whose item is a card |
| Chip match | Dashed grey underline | An ambient match whose item is a chip |
| Wake phrase | Gold, bold | The wake phrase that started a command |
| Asked term | Gold underline and a faint gold background | The span that resolved a voice command: the matched name only, not filler or category words |
| Nothing | Plain text | Unmatched words, **and matches on muted terms** |

- Fuzzy matches look the same as exact ones.
- A "Couldn't find" command highlights the wake phrase only.
- A follow-up request (the segment after a bare "Rules Lawyer") gets the asked highlight on its matched span.

### Interaction

- **Tapping a highlighted span** opens that span's item in the reader. That calls `FeedModel.select`, so it freezes the feed like any other touch.
- **Tapping plain text** does nothing in the game-day build. Corrections add a long-press later.
- **The strip never freezes.** When the feed is held, the strip keeps moving, because it's the proof that listening continues.

### Status text

When the app isn't listening, the strip says why in plain words instead of going blank, so a blank strip always means silence:

- "Not listening. Tap Start listening." (before the first start)
- "Paused"
- "Not listening: microphone permission is off"
- "Not listening: speech model unavailable"
- "Reconnecting…" (during engine restarts)

These match the listening indicator's states in the main spec.

### Transcription engine label

- A small, low-contrast label at the strip's trailing edge names the engine in use:
  - **Apple Speech** (`SpeechTranscriber`)
  - **Apple Dictation** (`DictationTranscriber`, the fallback)
  - **Whisper** (the contingency engine)
- The label is static text. It never animates or draws attention.
- **Tapping the listening indicator** in the top bar shows a small popover with the engine name, the locale (for example "English (US)"), and the input device ("iPad microphone" or the external mic's name). It works even when the strip is hidden.
- Settings → Listening shows the same details, read-only.
- The label is how a user, or the owner on game day, confirms which engine actually started. It's the in-app answer to "is `SpeechTranscriber` available on this iPad?"

## Corrections (designed now, built right after the game-day must-haves)

A **correction** maps a phrase the transcriber produces to an existing term, for example "gravel" to Grappled (condition).

**Updated 2026-12-10:** the strip selection now also offers **New term…**, and corrections can come from the new-term form. See [adding terms](2026-12-10-adding-terms-design.md#selecting-text-on-the-strip).

### Creating one from the strip

1. **Long-press** a word in the strip. The strip pauses while a selection is active, and the word is selected with drag handles.
2. **Drag a handle** to include neighboring words ("vein on"). Volatile text can't be selected. (Updated 2026-12-11: a selection can span finalized lines. See [adding terms](2026-12-10-adding-terms-design.md#selecting-text-on-the-strip).)
3. **Release** to show an action bar with **Treat as…**. Tapping outside cancels, and the strip resumes.
4. **Treat as…** opens a term picker:
   - A search field over all enabled packs, including muted terms.
   - Suggestions before you type: up to three of the closest card terms by edit distance to the selection, followed by items surfaced in the last five minutes.
5. **Guardrails**, shown inline before saving. They are warnings with a **Save anyway** button, never blocks:
   - **Common word:** if every selected word is in the everyday-word list: "'fire' is a common word. Expect false alarms when it's said for other reasons." (Updated 2026-12-10: "every", not "any", so "tol the dead" doesn't warn because of "the". Updated 2026-12-11: a single word of four letters or fewer no longer always warns. Corrections match exactly, so a short word carries no extra risk.)
   - **The everyday-word list** is every English word with a [wordfreq](https://github.com/rspeer/wordfreq) Zipf frequency of at least 5.0, about 100 uses per million words, or 2 to 3 times in a four-hour session. It has about 1,100 words, generated by `tools/everyday-words`. It keeps "main", "dead", "fire", "light", and "hold" and leaves out "vein", "gravel", "dagger", "sword", and "tall". The data is CC BY-SA 4.0, so the Attributions & licenses screen credits it. (Updated 2026-12-11: the cutoff was 3.5, about 3 uses per million words, which warned on "vein" and "gravel". Those come up about once in eight sessions, too rarely to be worth a warning.)
   - **Already taken:** if the phrase already matches another term: "'light' already matches Light (spell). Both will show." This uses the existing shared-phrase behavior.
6. **Hard rules:** a correction can't contain the wake phrase or any of its accepted mishearings. The picker explains why. (Updated 2026-12-10: saving is also blocked when no words are left once punctuation is removed, or when the phrase already finds the chosen term, because either would save nothing.)
7. **On save:**
   - The correction is stored.
   - The index is rebuilt.
   - The term surfaces in the feed immediately as a heard item, as if it had just been matched.
   - The selected text in the strip gains the term's highlight when the selection lies within one line. A selection across lines doesn't light up, because matching runs one line at a time (see "Within one finalized line").

### Matching rules

- **Exact only.** Corrections are added to the index as exact-only phrases. They never get fuzzy matching or derivatives, because a correction is already a mishearing, and fuzzing "gravel" would start catching "grovel."
- **Within one finalized line.** Matching runs one finalized line at a time, so a correction matches only when the whole phrase lands in one line. Punctuation inside the line doesn't matter: "vein, on" matches "vein on". If the transcriber splits the phrase across a pause ("vein." then "On the rug."), it doesn't match. (Added 2026-12-11. Matching across lines is deferred until real sessions show how often this happens.)
- **Muting the term** also silences its corrections, because mutes apply after matching. That's the existing rule.
- **Voice commands** use corrections too. "Rules Lawyer, gravel" resolves to Grappled.

### Storage and management

- Stored on the device as `Correction(phrase: normalized String, term: TermKey, createdAt: Date)`, separate from packs. The phrase plus the term is unique.
- Corrections survive reinstalling, updating, or reordering packs, because they're keyed by `TermKey`, not by pack entry. If no enabled pack has the term, the correction is kept but inactive. The list shows it as "inactive (term not in any enabled pack)."
- Settings → Content → **Corrections**: a searchable list of "phrase → term (category)" with swipe to delete. Adding corrections by hand from this screen is out of scope.
- Corrections are not exported in v1.

## Architecture changes

| Package | Change |
|---|---|
| `RulesContent` | `Normalizer.tokenize(_:) -> [Token]`, where `Token` holds the normalized text plus its `Range<String.Index>` in the original string. `tokens(_:)` stays, built on `tokenize`. |
| `TermMatcher` | `DetectionEngine.process` returns `ProcessedSegment { text, detections, highlights }`. A `Highlight` is a range in `text` plus a kind (`card`, `chip`, `wake`, `asked`) and the item's keys. `MatchableTerm` gains exact-only phrases, used only by corrections. |
| `Feed` | A new pure `TranscriptBuffer`: finalized `ProcessedSegment`s with timestamps, plus at most one volatile line. Its operations are `append(_:at:)`, `setVolatile(_:)`, and `prune(now:)`, with a 60-second window. (Now 3 minutes from the newest line, without `prune`; see [listening responsiveness](2026-12-10-listening-responsiveness-design.md).) |
| `Listening` | `TranscriptionEngine` emits both volatile and finalized text, and exposes `engineName`, the locale, and the input route for the label and popover. |
| `PackStore` | Persists corrections and merges them into the index build (corrections step). |
| App | `TranscriptStripView`, the engine label, the indicator popover, and the Settings toggle. Long-press selection and the term picker come in the corrections step. |

**Data flow:**

1. Volatile text goes from the engine to `TranscriptBuffer.setVolatile` and appears in the strip.
2. Finalized text goes to `DetectionEngine.process`, which produces a `ProcessedSegment`.
3. The segment's detections go to `FeedModel.apply`, and the whole segment goes to `TranscriptBuffer.append`.

## Testing

- **`Normalizer.tokenize`:** golden cases where the ranges map back to the original characters, across apostrophes ("Melf's"), curly quotes, accents, hyphens, and punctuation ("Rules, lawyer,").
- **`DetectionEngine` highlights,** using the real Phase 0 lines:
  - "Then I cast fireball, an Eldridge blast." highlights "fireball" and "Eldridge blast" as cards.
  - "Rules, lawyer, look up the light spell." highlights "Rules, lawyer" as the wake phrase and "light" as asked. The filler words and the category word "spell" stay plain.
  - "I cast vein on the rug." has no highlights.
  - A muted term's match has no highlight.
- **Corrections in the matcher:**
  - "gravel" maps to Grappled.
  - A correction never fuzzes ("grovel" doesn't match).
  - Muting Grappled silences "gravel."
  - "Rules Lawyer, gravel" resolves to Grappled.
- **`TranscriptBuffer`:**
  - The 60-second window.
  - A volatile line is replaced on update and cleared when a finalized segment arrives.
  - The order is preserved.
- **No snapshot tests** for the strip's look. The manual playtest checklist covers it.

## Build order and game-day line

This replaces the main spec's delivery phases:

0. Speech recognition test and eval harness (done; see the results doc)
1. Core logic (`RulesContent`, `TermMatcher`, `Feed`, including token ranges, highlights, and `TranscriptBuffer`), plus `tools/srd-converter` and the curated overlay for all SRD categories
2. `Listening`, wiring into `Feed`, the live transcript strip, and the engine label
3. Main screen: list, reader, freeze and resume, pin and mute. The bundled SRD pack loads straight from the app bundle through `PackValidator` until step 4.
4. `PackStore`: pack import, enable and disable, and search

   4b. [Listening responsiveness](2026-12-10-listening-responsiveness-design.md): early detection on settled in-progress text, and the rolling, scrollable strip

**Game-day line: steps 1–4 are the must-haves. Whatever is finished on game day goes to the table.**

5. Corrections, including the Settings → Corrections list
6. Settings and the muted-terms manager
7. My Entries and export
8. Fill with AI (Claude only)

Steps 5, 7, and 8 are detailed in [adding terms](2026-12-10-adding-terms-design.md#build-order).
9. Polish and accessibility

**Distribution for game day:** a development or TestFlight build signed with the owner's paid Apple Developer account. The target iPad is already on iPadOS 26. On first launch, the engine label confirms which engine started.

## Out of scope

- Saving, exporting, or sharing transcripts or audio in v1, in any mode, including for testing.
- Tapping plain text to search, or any other action besides corrections.
- Adding corrections by hand in Settings, and exporting corrections.
- Showing alternative transcriptions or confidence scores in the strip.
