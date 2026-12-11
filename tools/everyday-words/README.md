# Everyday words

Generates `Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt`, the list of common English words. The app warns when a correction is made only of these words, because a phrase like "fire" or "hold on" also comes up in ordinary talk.

A word is on the list when its [wordfreq](https://github.com/rspeer/wordfreq) Zipf frequency is at least 5.0, which is about 100 uses per million words, or 2 to 3 times in a four-hour session. That keeps "main", "dead", "fire", "light", and "hold" and leaves out "vein", "gravel", "dagger", "sword", and "tall".

## Regenerating

```bash
python3 -m venv /tmp/everyday-words
/tmp/everyday-words/bin/pip install -r tools/everyday-words/requirements.txt
/tmp/everyday-words/bin/python tools/everyday-words/generate.py Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt
```

The output is the same every time for the pinned wordfreq version.

## License

The word list is derived from wordfreq data, which is licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The generated file keeps that license and its attribution header. The app's Attributions & licenses screen must credit it.
