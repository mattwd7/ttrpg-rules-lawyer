# Phase 0 speech recognition results

Run on 2026-12-09 with `tools/eval-harness` (`SpeechTranscriber`, locale `en-US`, naive exact-phrase matcher, ±10 s tolerance). Pass bar from the spec: at least 80% of card terms caught and the wake phrase recognized at least 90% of the time.

## Setup

- **Source audio:** a YouTube video of a tabletop RPG session, played back from a laptop speaker. This is not a recording of a real table.
- **Background noise:** background music in the video, plus speaker compression from the playback.
- **Window:** 0:00 to 15:59 (0 to 959 s), 30 labeled mentions.
- **Capture device, iPad model, iPadOS version, microphone, number of people at the table:** iPad (9th gen), iPadOS version 18.6.2, built-in microphone. 7 people playing D&D in a youtube video playback and 1 human operator in the room occasionally addressing the "Rules Lawyer".
- **Wake phrase mentions:** the three "Rules Lawyer" lookups (6:09 "look at the stunned condition", 14:06 "what does the fireball spell do?", 15:01 "what does dash do?") read as scripted lookups, not ordinary table talk. Spoken as interjections by the human operating youtube playback on the laptop.
- **Recording kept locally** by the project owner and not deleted, so the results can be re-scored. It is git-ignored under `tools/eval-harness/recordings/`.

## Baseline report

Scored with `terms.json` as of commit `978de49`. That commit added the terms the labels mention (Longsword, Hand Axe, Dagger, Thorn Whip, Sympathetic Binding, Shield of Faith, Catapult, Smother, Bane) with no aliases, plus a `sprint` alias on the chip term Dash. Chips are not scored, so it doesn't affect recall (it does add to the chip detection count, in both runs).

```
Phase 0 results (window 0:00–15:59)
Card terms caught: 19/25 (76%)  [target ≥ 80%]
Card precision: 19/20 (95%)
Chip detections: 8
Wake phrase recognized: 3/3 (100%)  [target ≥ 90%]
Result: FAIL
Missed mentions:
  [0:57] Longsword (card): "... I'm gonna sprint, uh, toward that sort of, uh, long sword headed for that poor guy ..."
  [4:27] Thorn Whip (card): "Four. Four? Yes. ... So this is the Thorwood cantrip, is what you're doing? ..."
  [4:45] Grappled (card): "... It's not gravel, it eventually fights its way off the wick ..."
  [6:30] Channel Divinity (card): "... I will do sympathetic binding. ... can I cast the spell as a bowel section? Okay, I'll do Shield of Faith, or as I call it, Shield of Help."
  [12:57] Bane (card): "... I cast vein on. I'm gonna go for bane on the rug. Oh, bane on... The kitchen knife and lets do bane on the store. ..."
  [15:36] Bane (card): "... Oh, the main. Bain. Oh. The broom. ..."
False alarms:
  [6:56] Concentration: "concentration, so I have a constitution marker on you."
```

(Nearby transcript text is trimmed to the relevant part. The full text is in the local `session.jsonl`.)

## With curated aliases

Scored with the current `terms.json` (commit `98f17ae`):

```
Phase 0 results (window 0:00–15:59)
Card terms caught: 20/25 (80%)  [target ≥ 80%]
Card precision: 20/21 (95%)
Chip detections: 8
Wake phrase recognized: 3/3 (100%)  [target ≥ 90%]
Result: PASS
```

The one extra catch is Longsword at 0:57, from the alias `long sword` (the transcriber wrote two words). This alias was chosen after reading this same transcript, so the improvement is in-sample. It is exactly on the 80% bar.

Aliases added since the seed list (commits `978de49` and `98f17ae`; full list: `git diff 086ea69 98f17ae -- tools/eval-harness/terms.json`): mostly plural and inflected forms (for example `fireballs`, `daggers`, `grappling`, `poison`), a few spelling variants (`eldrich blast`, `wildshape`, `long sword`, `handaxe`), and more wake-phrase variants (`roles lawyer`, `role lawyer`, `rules lawyer's`). None of the added aliases is a known mishearing. Terms added for the labels: Longsword, Hand Axe, Dagger, Thorn Whip, Sympathetic Binding, Shield of Faith, Catapult, Smother, Bane.

## Candidate aliases for the SRD overlay

Each mishearing maps to its term. None of these is applied in `terms.json`.

| Heard as | Term | Note |
|---|---|---|
| `long sword` | Longsword | Applied. Spelling variant. |
| `gravel` | Grappled | Risky as an alias: a common word that will raise false alarms. |
| `vein on`, `bain`, `the main` | Bane | `vein` and `main` are common words. Likely needs context, not an alias. |
| `the Thorwood cantrip`, `Four. Four?` | Thorn Whip | Heard as unrelated words. Not aliasable. |
| `sympathetic binding` | Channel Divinity | Not a mishearing. A different term was spoken and the label may be wrong. See the notes below. |

## Wake phrase mishearings

The wake phrase was transcribed correctly all three times, as "Rules lawyer" (at about 6:10, 14:06 and 15:01). There were no mishearings in this sample. The wake aliases in `terms.json` were not exercised.

## Notes and limitations

- **Sample size:** 25 card mentions means one mention is 4 points. A rough 95% interval on 19/25 is about 57% to 89%, so 76% versus 80% cannot be separated. The wake phrase had only 3 mentions (the protocol asked for about 10), so 3/3 does not establish 90%.
- **Clustering:** the six baseline misses come from five terms (Bane twice). Rare single-word card names such as Bane are the weak spot.
- **Recording conditions:** a produced show played through a laptop speaker is not a real table with an iPad in the middle. It probably has cleaner speech and no crosstalk or dice, but it adds music and speaker compression. The effect on recall at a real table is unknown.
- **Scripted lookups:** two of the card hits (Stunned at 6:13 and Fireball at 14:09) sit directly after a scripted "Rules Lawyer" lookup. Without them, recall on ordinary conversation is 17/23 (74%) at baseline and 18/23 (78%) with aliases. The alias-boosted 80% depends on those two hits.
- **Possible missing label:** the false alarm at 6:56 ("concentration, so I have a constitution marker on you") is literally the word "concentration". If it was spoken in the audio, it is a missing label rather than a false alarm and true precision may be 100%.
- **Possible label problem:** the miss at 6:30 labeled Channel Divinity sits next to the labeled Sympathetic Binding mention at 6:27 and the transcript does not contain "channel divinity" nearby. Worth re-listening to confirm the 6:30 label.
- **Deferred:** battery, thermal and live finalization latency (Listening plan).

## Decision

**FAIL for now (borderline). Try the first fallback and re-test before committing to `SpeechTranscriber`.**

The baseline is 76% card recall against an 80% bar. The curated-alias run reaches exactly 80%, but only through an alias chosen after reading this transcript, so I don't count it as a pass. The wake phrase did well (3/3) but the sample is far too small to support the 90% bar. The recording is also not a real table. The next step is a short recording (about 20 minutes) at an actual table with the iPad flat in the middle, with at least 10 "Rules Lawyer" mentions. If recall is still near 80%, try a USB-C conference microphone (README section 5, fallback 1). If a clean re-test passes, switch this decision to PASS and proceed with `SpeechTranscriber`.

The project owner can override this call. The numbers above are the evidence.

## Decision override

**Overridden by the project owner on 2026-12-09: proceed with `SpeechTranscriber`.**

The measured result above is unchanged: a baseline FAIL at 76%, 80% only with in-sample aliases, and a weak wake phrase sample. The owner is proceeding anyway. The reason is that the goal is to get the app built and tested at a real D&D table in time for the next session, and to iterate on the experience of that playthrough. That playthrough is expected to give better evidence than this recording did.

What this means for the build:

- **Keep the engine swappable.** Transcription must sit behind the `TranscriptionEngine` protocol from the first Listening commit, as the design spec requires (Listening section). A fake engine drives tests. The fallbacks stay in the spec's order: a USB-C conference microphone, then `DictationTranscriber` with the far-field hint and contextual strings, then a Whisper-based engine.
- **Gather evidence during the first real session.** The app saves nothing: no audio and no transcripts. Evidence comes from watching the app at the table. For a scored re-test, record separately with Voice Memos, following the README protocol (the table's consent, a labeled 15-minute window, at least 10 "Rules Lawyer" mentions).
- **Reopen the decision if** card recall on a real-table re-test is below 80%, or if the wake phrase is below 90%. Also reopen it if the alias gains here don't carry over to new audio.
- **Device check first.** The iPad used for this recording runs iPadOS 18.6.2. `SpeechTranscriber` needs iPadOS 26, and the spec lists device support as unverified. Confirm the target iPad can run iPadOS 26 and that `SpeechTranscriber.isAvailable` is true on it before the session. If it isn't, the `DictationTranscriber` fallback in the spec applies and the plan changes.
