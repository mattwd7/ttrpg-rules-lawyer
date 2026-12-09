#!/bin/sh
# Downloads the pinned 5e-database SRD 5.1 files into tools/srd-converter/source (git-ignored).
set -eu

COMMIT=a6212beb4b278917c2cff41c2b04c4ef4f3e0d6f
BASE="https://raw.githubusercontent.com/5e-bits/5e-database/$COMMIT/src/2014/en"
DEST="$(cd "$(dirname "$0")" && pwd)/source"

mkdir -p "$DEST"
for name in Conditions Spells Equipment Magic-Items Features Traits Weapon-Properties Feats Rule-Sections; do
    curl --fail --silent --show-error --location "$BASE/5e-SRD-$name.json" --output "$DEST/5e-SRD-$name.json"
    echo "Downloaded 5e-SRD-$name.json"
done
