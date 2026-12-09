# Phase 0 speech evaluation

Measures how well Apple's on-device `SpeechTranscriber` hears rules terms and the "Rules Lawyer" wake phrase at a real table, before any app UI is built. The go/no-go bar comes from the design spec: **at least 80% of card terms caught** and **the wake phrase recognized at least 90% of the time**.

## Privacy

- Get everyone at the table to agree before recording.
- Recordings and transcripts go in `tools/eval-harness/recordings/`, which is git-ignored. Never commit them.
- Recordings may stay on your computer for re-scoring. They never leave `recordings/`.
- Record with a separate app such as Voice Memos. Rules Lawyer itself never saves audio or transcripts.

## 1. Record a session

1. On the iPad, open **Settings → Apps → Voice Memos** and set **Audio Quality** to **Lossless**. (Menu names can vary by iPadOS version.)
2. Put the iPad **flat in the middle of the table, plugged in**, exactly as Rules Lawyer will be used.
3. Before starting, ask the table to say **"Rules Lawyer, look up …"** naturally about 10 times during the session, for example "Rules Lawyer, look up stunned." Don't use a special voice.
4. Record at least 60 minutes that include combat.
5. AirDrop the `.m4a` to this Mac and move it to `tools/eval-harness/recordings/session.m4a`.

## 2. Transcribe

```bash
swift run --package-path tools/eval-harness eval-harness transcribe \
  tools/eval-harness/recordings/session.m4a \
  -o tools/eval-harness/recordings/session.jsonl
```

The first run downloads Apple's speech model. An hour of audio takes a few minutes.

## 3. Label a 15-minute window

1. Pick a 15-minute stretch with combat. Note its start and end in seconds from the start of the recording.
2. **Listen to the audio**, not the transcript. Write down every mention of a term in `terms.json` and every "Rules Lawyer," with the time in seconds. Use the transcript only to navigate.
3. If someone says a term that isn't in `terms.json`, add it with `"kind": "card"` or `"chip"`. Single everyday words are chips; everything else is a card; conditions are always cards.
4. Save the labels as `tools/eval-harness/recordings/labels.json`:

```json
{
  "windowStart": 1800,
  "windowEnd": 2700,
  "mentions": [
    {"time": 1812.5, "term": "Fireball"},
    {"time": 1840, "term": "Rules Lawyer"},
    {"time": 1841, "term": "Stunned"}
  ]
}
```

Label each mention with the term's canonical `name` from `terms.json` (for example `"Dash"`, not its alias `"Sprint"`). Aliases only help the matcher recognize alternate wordings in the transcript.

## 4. Score

From `tools/eval-harness/`:

```bash
swift run eval-harness score \
  --transcript recordings/session.jsonl \
  --labels recordings/labels.json
```

`score` refuses to run, with an error naming the problem, when:
- a label uses a term that isn't a `name` in the terms file (aliases don't count),
- a label's time is outside `windowStart`–`windowEnd`, or
- the terms file has two entries whose names are the same after normalization (case, punctuation and spacing are ignored).

**Record this first score as the baseline before changing anything.** Then:

- **Missed mentions** show the nearby transcript text, which is how the transcriber actually heard each term (for example "Eldridge blast"). Copy each mishearing into `docs/phase0-results.md` as a candidate alias for the SRD overlay.
- To see how much curated aliases would help, add them to `terms.json` and re-score. Report that number separately from the baseline.

## 5. If it fails

Try these in order, re-recording a shorter session (about 20 minutes) and re-scoring after each:

1. A USB-C conference microphone plugged into the iPad.
2. `DictationTranscriber` with the `farField` content hint and up to 100 contextual strings. This needs a variant of the `transcribe` command.
3. A Whisper-based engine.
