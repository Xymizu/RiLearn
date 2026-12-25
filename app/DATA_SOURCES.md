# Data sources

The bundled material is for local testing only. Do not publish or distribute
it until the rights and licenses for every source have been confirmed.

## Bundled CSV assets

The app loads six bundled CSV files from `assets/data/`. Each row has three
columns: `id,front,detail`. The `id` column is stable and is what saved
progress refers to, so rows may be reordered or edited without losing progress.

| File | Deck | Kind | Rows |
|---|---|---|---|
| `kotoba-n5.csv` | Kotoba N5 | kosakata | 1,052 |
| `kotoba-pelajaran-26-50.csv` | Kotoba N4 | kosakata | 1,084 |
| `kanji-n5.csv` | Kanji N5 | kanji | 354 |
| `kanji-n4.csv` | Kanji N4 | kanji | 290 |
| `kotoba-n3.csv` | Kotoba N3 | kosakata | 1,706 |
| `kanji-n3.csv` | Kanji N3 | kanji | 597 |

Total: 5,083 cards. IDs follow `<kind>-<level>-<0001>` (for example
`kotoba-n5-0001`, `kanji-n4-0001`). User-imported CSV files still accept two
columns (`front,detail`) without IDs; the app generates stable IDs for the
imported deck and stores those cards in `decks/<deckId>.json`.

## Supplied source notes

| Source | Used for | Provenance status |
|---|---|---|
| `kanji-n4.md` | Kanji N4 material | License not stated in file |
| `kotoba_pelajaran_26-50_per_bab.md` | Kotoba N4 material | License not stated; refers to book scans |
| `PATOKAN_N3.md` | Kanji and kotoba N3 material | License not stated; mentions KANJIDIC2 as a frequency reference |

These files were supplied locally for testing on 31 October 2026. The app does
not claim that their translations or selection are authoritative.

## Historical importer

`tool/import_sources.mjs` (and `tool/import_sources.py` for environments with
Python) were early development importers that produced `cards.json`. That file
is no longer loaded by the app; the runtime reads only the six CSV assets
above. Treat those tools as historical reference unless they are updated to
emit the current three-column CSV format.

## Local app data

- `rilearn.json` in the app documents directory stores settings, progress
  (including FSRS fields), streak, daily history, deck metadata, overrides for
  built-in cards, hidden/deleted markers, groups, and `lastBackupAt`.
- `decks/<deckId>.json` stores the card lists for imported or added custom
  cards.
- `rilearn.json.bak` is the previous main-file snapshot; corrupt files are
  quarantined as `.corrupt` and recovered from `.bak` when possible.
- `backups/pre-restore-*.json` is created automatically before a restore.
- Older installs used `jpnarabu.json`; it is copied to `rilearn.json` on first
  launch, and legacy `customCards` inside it are migrated into `decks/`.
