import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/data/services/fsrs_scheduler_service.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('antrian FSRS hanya berisi kartu due dan baru', () async {
    final file = _tempFile('fsrs-queue');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = StudyStore(storageFile: file)
      ..cards = [_card('a', 1), _card('b', 2)]
      ..settings.fsrsNewCardsPerDay = 10;
    store.settings.deckSchedulers[_deck.id] = SchedulerMode.fsrs;

    expect(store.dueCardsForDeck(_deck), hasLength(2));

    await store.reviewCard(store.cards.first, ReviewRating.good);

    final queue = store.dueCardsForDeck(_deck);
    expect(queue, hasLength(1));
    expect(queue.single.id, 'b');
    expect(store.queueCountsForDeck(_deck).newCards, 1);
    expect(store.queueCountsForDeck(_deck).due, 0);

    await store.save();
    final reloaded = StudyStore(storageFile: file);
    await reloaded.load();

    expect(reloaded.schedulerModeFor(_deck.id), SchedulerMode.fsrs);
    expect(reloaded.progressFor('a').fsrsState, isNotNull);
    expect(reloaded.progressFor('a').fsrsDue, isNotNull);
  });

  test('batas kartu baru per hari membatasi antrian', () {
    final store = StudyStore()
      ..cards = [_card('a', 1), _card('b', 2), _card('c', 3)]
      ..settings.fsrsNewCardsPerDay = 1;
    store.settings.deckSchedulers[_deck.id] = SchedulerMode.fsrs;

    final queue = store.dueCardsForDeck(_deck);

    expect(queue, hasLength(1));
    expect(queue.single.id, 'a');
  });

  test('daily target nonaktif tetap menambah streak dari satu aktivitas', () {
    final store = StudyStore()
      ..settings.dailyTargetEnabled = false
      ..settings.dailyTarget = 50
      ..cards = [_card('a', 1)];

    store.recordCard(store.cards.single);

    expect(store.activityToday(), 1);
    expect(store.streak.current, 1);
    expect(store.streak.longest, 1);
  });

  test('daily target aktif menahan streak sebelum target tercapai', () {
    final store = StudyStore()
      ..settings.dailyTargetEnabled = true
      ..settings.dailyTarget = 2
      ..cards = [_card('a', 1)];

    store.recordCard(store.cards.single);
    expect(store.streak.current, 0);

    store.recordCard(store.cards.single);
    expect(store.streak.current, 1);
  });
}
