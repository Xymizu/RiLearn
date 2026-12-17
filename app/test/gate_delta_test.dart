import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/data/services/fsrs_scheduler_service.dart';
import 'package:jpnarabu_app/domain/models/blocker_models.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';

const _deck = StudyDeck(
  id: 'test-deck',
  name: 'Test Deck',
  category: CardCategory.kotoba,
  level: CardLevel.n5,
  isBuiltIn: false,
);

StudyCard _card(String id, int order) => StudyCard(
  id: id,
  category: CardCategory.kotoba,
  level: CardLevel.n5,
  front: 'kata$id',
  reading: 'かな',
  romaji: '',
  meaning: 'arti',
  example: '',
  order: order,
  deckId: _deck.id,
);

File _tempFile(String name) => File(
  '${Directory.systemTemp.path}/jpnarabu-$name-'
  '${DateTime.now().microsecondsSinceEpoch}.json',
);

StudyStore _store(File file) {
  final store = StudyStore(storageFile: file)
    ..cards = [_card('a', 1), _card('b', 2)];
  store.customDecks.add(_deck);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reviewCard di gerbang mengirim delta dan tidak menyimpan file', () async {
    final file = _tempFile('gate-review');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = _store(file);
    final deltas = <GateProgressDelta>[];
    store.gateDeltaSink = deltas.add;
    final reviewedAt = DateTime.utc(2026, 5, 1, 8, 30);

    await store.reviewCard(store.cards.first, ReviewRating.good, now: reviewedAt);

    expect(deltas, hasLength(1));
    expect(deltas.single.mode, SchedulerMode.fsrs);
    expect(deltas.single.rating, 'good');
    expect(deltas.single.cardId, 'a');
    expect(deltas.single.reviewedAt, reviewedAt);
    expect(store.history, isEmpty);
    expect(file.existsSync(), isFalse);
  });

  test('recordCard di gerbang mengirim delta manual tanpa aktivitas', () {
    final store = StudyStore();
    store.cards = [_card('a', 1)];
    store.customDecks.add(_deck);
    final deltas = <GateProgressDelta>[];
    store.gateDeltaSink = deltas.add;
    store.progressFor('a').memorized = true;

    store.recordCard(store.cards.first);

    expect(deltas, hasLength(1));
    expect(deltas.single.mode, SchedulerMode.manual);
    expect(deltas.single.memorized, isTrue);
    expect(deltas.single.difficult, isFalse);
    expect(store.history, isEmpty);
  });

  test('applyGateDeltas menerapkan delta FSRS lalu menyimpan', () async {
    final file = _tempFile('gate-apply-fsrs');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = _store(file);
    final reviewedAt = DateTime.now().subtract(const Duration(minutes: 1)).toUtc();

    await store.applyGateDeltas([
      GateProgressDelta(
        id: 'delta-1',
        cardId: 'a',
        deckId: _deck.id,
        mode: SchedulerMode.fsrs,
        rating: 'good',
        reviewedAt: reviewedAt,
      ),
    ]);

    final item = store.progressFor('a');
    expect(item.timesSeen, 1);
    expect(item.fsrsState, isNotNull);
    expect(item.fsrsDue, isNotNull);
    expect(store.history.single.cards, 1);
    expect(file.existsSync(), isTrue);

    final reloaded = StudyStore(storageFile: file);
    await reloaded.load();
    expect(reloaded.progressFor('a').timesSeen, 1);
    expect(reloaded.progressFor('a').fsrsState, isNotNull);
  });

  test('applyGateDeltas menerapkan delta manual dan mengabaikan kartu asing',
      () async {
    final file = _tempFile('gate-apply-manual');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = _store(file);
    final reviewedAt = DateTime.utc(2026, 6, 1, 9);

    await store.applyGateDeltas([
      GateProgressDelta(
        id: 'delta-1',
        cardId: 'a',
        deckId: _deck.id,
        mode: SchedulerMode.manual,
        memorized: true,
        difficult: false,
        reviewedAt: reviewedAt,
      ),
      GateProgressDelta(
        id: 'delta-2',
        cardId: 'tidak-ada',
        deckId: _deck.id,
        mode: SchedulerMode.manual,
        reviewedAt: reviewedAt,
      ),
    ]);

    final item = store.progressFor('a');
    expect(item.timesSeen, 1);
    expect(item.memorized, isTrue);
    expect(item.difficult, isFalse);
    expect(store.history.single.cards, 1);
  });
}
