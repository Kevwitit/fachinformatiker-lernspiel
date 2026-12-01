#!/usr/bin/env bash
# Sicherheitstests der Rangliste (ohne Netlify, mit Speicher-Attrappe).
#   bash tool/rangliste_test/run.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
cp -r "$ROOT/netlify" "$TMP/"
mkdir -p "$TMP/node_modules"
cp -r "$ROOT/tool/rangliste_test/mock/@netlify" "$TMP/node_modules/"
cp "$ROOT/tool/rangliste_test/angriff.mjs" "$TMP/"
cd "$TMP"
node --experimental-strip-types --no-warnings angriff.mjs | tee out.txt
grep -q "Alle Tests bestanden" out.txt
