# SRD converter

Builds the bundled `content/srd-5.1.json` pack from the SRD 5.1 data in [5e-database](https://github.com/5e-bits/5e-database) plus the hand-curated `overlay.json`.

```sh
tools/srd-converter/fetch-source.sh
swift run --package-path tools/srd-converter srd-converter
swift test --package-path tools/srd-converter
```

- `fetch-source.sh` downloads a pinned commit into `source/`, which is git-ignored. Never commit it.
- Curation lives only in `overlay.json`: everyday words (chips), display-size overrides, extra aliases, exclusions, and the class features, species traits, actions and rules picked from the SRD. Regenerating never loses it.
- Bump `--version` whenever the generated pack changes, so installed copies update.
- The run fails on an overlay ID that isn't in the pack, a missing section heading, two entries with the same category and name, or a pack the app's validator rejects.

Licensing: the SRD 5.1 text is CC-BY-4.0 (attribution is in the pack's `license` field). 5e-database is MIT, Copyright (c) 2018-2020 Adrian Padua, Christopher Ward.
