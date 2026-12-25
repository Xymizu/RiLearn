# RiLearn

RiLearn is an offline flashcard app for learning Japanese (Kotoba and Kanji
N5–N3) built with Flutter. Built-in material ships as CSV assets; users can
also import their own CSV decks, study with manual or FSRS scheduling, track
daily streaks, and back up/restore progress as local JSON.

## Requirements

- Flutter stable
- Dart included with Flutter
- Android SDK for Android builds
- macOS with Xcode for iOS builds

## Run

From this directory:

```bash
flutter pub get
flutter run
```

## Validate

```bash
flutter analyze
flutter test
```

## Local data

- Main data: `rilearn.json` in the app documents directory (`jpnarabu.json`
  from older installs is copied automatically on first launch).
- Imported/custom cards: `decks/<deckId>.json`.
- Safety copies: `rilearn.json.bak`; corrupt files are moved to `.corrupt`.
- Automatic pre-restore backups: `backups/pre-restore-*.json`.

See `DATA_SOURCES.md` for material provenance, CSV format, and counts.
