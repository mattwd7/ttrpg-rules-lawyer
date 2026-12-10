# Listening responsiveness and the rolling transcript: design

**Date:** 2026-12-10
**Status:** Approved by the owner
**Changes:** [Rules Lawyer v1 design](2026-12-08-rules-lawyer-v1-design.md) ("Matching" and "Privacy") and [live transcript design](2026-12-09-live-transcript-design.md) (the strip's content and buffer). Where they disagree, this document wins.

## Summary

Two changes from the owner's first run on the iPad:

1. **Terms are detected while people are still talking.** Today, highlights, feed cards, the reader, the chime, and voice commands all wait for finalized text. On the owner's iPad that can take up to 60 seconds of nonstop talk.
2. **The live transcript keeps its text until newer speech replaces it, and can be scrolled back.** Today, finalized lines disappear 60 seconds after they were heard, even during silence.

## Why: what the measurements showed

A 3-minute spoken reading of `docs/test-script-combat-encounter.md` (synthesized with `say`, nonstop, with only short sentence pauses) was streamed in real time through the app's exact engine settings on a Mac:

| Engine setup | First finalized text | Finalized text arrives every | Word accuracy vs the script |
|---|---|---|---|
| Apple Dictation as the app configures it (`farField`, `volatileResults`, `frequentFinalization`) | 61 s | ~60 s (one 100–180 word block) | 0.91 |
| The same, with the `shortForm` hint or no hint | 61 s | ~60 s | 0.91 |
| The same, forcing `finalize(through:)` every 2–3 s, at any time or at word boundaries | 2–5 s | 2–5 s | 0.82–0.88; words at the cuts go missing ("darkvision", "you can") |
| Apple Speech (`SpeechTranscriber`, `volatileResults`) | 4 s | ~4 s | 0.93 |
| Apple Speech with `fastResults` added | 3 s | ~2 s | 0.93 |

- Dictation's in-progress (volatile) text kept up with speech: it was at most 0.2 s behind.
- The owner's iPad (9th gen) can't run Apple Speech, so it always uses Dictation.
- Simulating detection on in-progress text: a term that stayed unchanged for 1 second caught 47 of 50 mentions a median of 29 s before Dictation finalized them. The 2 terms caught early but missing from the final text ("Bless", "Magic Missile") were in the script; it was the final text that dropped them.
- Caveat: clean synthesized speech, not a table microphone. Real tables will revise in-progress text more often, which is why a term must stay unchanged for a full second.

## 1. Detecting terms in in-progress text

### Settled words

- A word of the in-progress text is **settled** once it has stayed unchanged for **1 second**. Comparison uses normalized tokens, so a change in case or punctuation ("dash" to "Dash.") doesn't reset it.
- The settled part is a prefix: if a word changes, it and everything after it start settling again.
- When the in-progress text stops changing for 1 second (the speaker paused), all of it is settled. The session checks this on its once-a-second tick, so no extra timer is needed.
- A new in-progress hypothesis that doesn't share a prefix with the previous one (for example the first one after a finalized segment) starts with nothing settled.

### What runs early

- The detection engine gets a **preview**: it matches the settled prefix of the in-progress text with the current index, mutes, and command setting, and doesn't change the engine's state (no follow-up window starts).
- **Waiting for longer terms.** Until the whole in-progress text is settled, an ambient match waits while the settled words at the end could still grow into a longer term, and a voice command waits for a settled word after the name. This stops "Shield" from firing while "Shield of Faith" is still being said, and "Rules lawyer, look up magic" from resolving before "missile".
- **Ambient matches** (`heard`) and **resolved voice commands** (`asked`) can be applied early. Applying is exactly what a finalized segment does today: `FeedModel.apply`, and the chime for `asked`.
- **Final-only:** "Couldn't find" (`notFound`), because it needs the whole request; and follow-up requests after a bare "Rules lawyer", because they depend on the engine's follow-up state.

### Never twice

- The session keeps a list of **early detections waiting for confirmation**.
- On each preview, a detection is applied only if the preview has more of it than the waiting list does (matching on the detection's kind and keys). Applied ones join the list.
- When a finalized segment arrives, the engine processes it as today. Each of its detections that is on the waiting list is removed from the list and **not** applied again. The others are applied as usual.
- Unconfirmed detections stay on the list, so a later in-progress hypothesis that still contains them doesn't re-apply them (Apple Speech often finalizes part of what's in progress). Entries expire **90 seconds** after they were applied, longer than Dictation's 60-second limit.
- A term that was applied early and then disappears from the transcript stays in the feed. The measurements suggest such terms are usually right, and a removed card would be more confusing than an extra one.

### In the strip

- Settled in-progress words that matched get their highlight right away (the same styles as finalized text), on top of the dimmed italic text. Tapping them opens the item, like a finalized highlight.
- Unsettled words stay plain dimmed italic, as today.

### Apple Speech

- `SpeechTranscriber` adds the `fastResults` reporting option. Dictation's settings don't change.

## 2. The rolling, scrollable transcript

### What's kept

- The transcript buffer keeps finalized lines heard within **3 minutes of the newest line**, not of the current time. Nothing disappears during silence; old lines leave only when newer speech pushes them past 3 minutes.
- Memory only, as before. Quitting the app clears it. Pausing, interruptions, and restarts keep it; they still clear in-progress text.

### Scrolling

- The strip stays **1 or 3 lines tall** (unchanged). Its content now scrolls through the whole buffer.
- **Following:** while scrolled to the bottom, the strip shows the newest text as it arrives, as today.
- **Scrolling back:** dragging the strip's text down to earlier lines stops it following. A small **"Jump to latest"** button appears at the strip's trailing edge. Scrolling counts as a touch, so it holds the feed.
- **Returning to live:** tapping "Jump to latest", scrolling to the bottom, or whenever the feed resumes (after the idle period, or the user taps "Show new").
- The drag handle and its collapse/expand gesture are unchanged.

### Status text

- "Paused", "Not listening…", and the other status lines now appear after the kept text, as the last line, instead of in a blank strip.

## Privacy (updated)

- The app never saves audio or transcripts. The transcript is kept only in memory, about the last 3 minutes of speech, and is cleared when the app quits. There is no recording or export mode.

## Architecture changes

| Package | Change |
|---|---|
| `TermMatcher` | A pure `SettledText` tracker (in-progress updates in, settled token count out); `PhraseIndex.couldExtend`, which says whether the words at the end could still become a longer term; and `DetectionEngine.preview(_:settledTokens:)`, which returns a `ProcessedSegment` without changing state. The text counts as fully settled when every token is settled. |
| `Feed` | `TranscriptBuffer` keeps lines within 3 minutes of its newest line; `prune(now:)` goes away. It also stores the in-progress preview's highlights. |
| `Listening` | `SpeechTranscriber` adds `fastResults`. |
| `LiveSession` | `SessionModel` runs previews on in-progress updates and on its tick, applies early detections, keeps the waiting list, and skips confirmed ones on finalization. `StripWords` draws in-progress highlights. |
| `AppUI` | The strip scrolls, follows the newest text, shows "Jump to latest", holds the feed when scrolled, and returns when the feed resumes. |

## Testing

- **`SettledText`** (with a controlled clock): settling after 1 second; a changed word resets it and everything after it; case and punctuation changes don't; a fully paused hypothesis settles completely; a new hypothesis starts unsettled.
- **`DetectionEngine.preview`:** waiting for longer terms (no "Shield" while "Shield of Faith" could still form; it fires once a different word settles or everything settles); a voice command waits for a word after the name; `asked` resolves early; `notFound` and follow-ups don't; the engine's follow-up state is untouched.
- **`SessionModel`:** an early detection reaches the feed before finalization; the finalized segment doesn't apply it twice; a partly finalized hypothesis doesn't re-apply what's still in progress; waiting entries expire after 90 seconds; muted terms stay silent early; the chime plays once.
- **`TranscriptBuffer`:** the 3-minute window counts from the newest line; nothing is dropped during silence.
- **UI tests (demo mode):** scrolling back shows "Jump to latest" and holds the feed; tapping it returns to the newest line; the strip returns when the feed resumes.
- **Owner's iPad checklist:** read the combat script nonstop and check that cards appear within about 2 seconds of each term; scroll back during a pause.

## Build order

This is **step 4b**, before corrections (step 5), because corrections' long-press works on the strip's lines, including scrolled-back ones.

## Out of scope

- A taller strip for reviewing history.
- Removing a feed item when an early detection is never confirmed.
- Forced finalization of Dictation.
- Settings for the settle delay or history length.
