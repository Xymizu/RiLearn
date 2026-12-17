import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/blocker_models.dart';
import '../../domain/models/card_models.dart';
import '../services/fsrs_scheduler_service.dart';
import '../sources/csv_card_loader.dart';

typedef GateDeltaSink = void Function(GateProgressDelta delta);

class StudyStore extends ChangeNotifier {
  StudyStore({this.storageFile, this.gateDeltaSink});

  final File? storageFile;
  GateDeltaSink? gateDeltaSink;
  List<StudyCard> cards = [];
  final Map<String, CardProgress> progress = {};
  UserSettings settings = UserSettings();
  Streak streak = Streak();
  final List<DailyLog> history = [];
  DateTime? lastBackupAt;

  final List<StudyDeck> customDecks = [];
  final List<StudyCard> customCards = [];
  final Map<String, StudyCard> cardOverrides = {};
  final Set<String> deletedBuiltInCardIds = <String>{};
  final Set<String> hiddenDeckIds = <String>{};
  final Set<String> builtInCardIds = <String>{};
  final List<StudyGroup> groups = [];

  final Map<String, List<StudyCard>> _deckCardsCache = {};
  Timer? _saveTimer;

  static const List<StudyDeck> _builtInDecks = [
    StudyDeck(
      id: 'kotoba-n5',
      name: 'Kotoba N5',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      isBuiltIn: true,
    ),
    StudyDeck(
      id: 'kanji-n5',
      name: 'Kanji N5',
      category: CardCategory.kanji,
      level: CardLevel.n5,
      isBuiltIn: true,
    ),
    StudyDeck(
      id: 'kotoba-n4',
      name: 'Kotoba N4',
      category: CardCategory.kotoba,
      level: CardLevel.n4,
      isBuiltIn: true,
    ),
    StudyDeck(
      id: 'kanji-n4',
      name: 'Kanji N4',
      category: CardCategory.kanji,
      level: CardLevel.n4,
      isBuiltIn: true,
    ),
    StudyDeck(
      id: 'kotoba-n3',
      name: 'Kotoba N3',
      category: CardCategory.kotoba,
      level: CardLevel.n3,
      isBuiltIn: true,
    ),
    StudyDeck(
      id: 'kanji-n3',
      name: 'Kanji N3',
      category: CardCategory.kanji,
      level: CardLevel.n3,
      isBuiltIn: true,
    ),
  ];

  List<StudyDeck> get builtInDecks => _builtInDecks;

  List<StudyDeck> get visibleDecks => [
    ..._builtInDecks,
    ...customDecks,
  ].where((deck) => !hiddenDeckIds.contains(deck.id)).toList();

  List<StudyCard> get visibleCards => cards
      .where((card) => !hiddenDeckIds.contains(card.resolvedDeckId))
      .toList();

  int get totalVisibleCards => visibleCards.length;

  StudyDeck? deckById(String id) {
    for (final deck in _builtInDecks) {
      if (deck.id == id) return deck;
    }
    for (final deck in customDecks) {
      if (deck.id == id) return deck;
    }
    return null;
  }

  StudyDeck builtInDeck(CardCategory category, CardLevel level) =>
      _builtInDecks.firstWhere(
        (deck) => deck.category == category && deck.level == level,
        orElse: () => StudyDeck(
          id: '${category.name}-${level.name}',
          name: '${category.name} ${level.name.toUpperCase()}',
          category: category,
          level: level,
          isBuiltIn: true,
        ),
      );

  List<StudyCard> cardsForDeck(StudyDeck deck) => _deckCardsCache.putIfAbsent(
    deck.id,
    () => cards.where((card) => card.resolvedDeckId == deck.id).toList(),
  );

  void _invalidateCardCaches() => _deckCardsCache.clear();

  StudyGroup? groupById(String id) {
    for (final group in groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  List<StudyDeck> decksForGroup(StudyGroup group) {
    final result = <StudyDeck>[];
    for (final id in group.deckIds) {
      final deck = deckById(id);
      if (deck != null) result.add(deck);
    }
    return result;
  }

  List<StudyDeck> visibleDecksForGroup(StudyGroup group) => decksForGroup(
    group,
  ).where((deck) => !hiddenDeckIds.contains(deck.id)).toList();

  int cardCountForGroup(StudyGroup group) {
    var total = 0;
    for (final deck in visibleDecksForGroup(group)) {
      total += cardsForDeck(deck).length;
    }
    return total;
  }

  int memorizedCountForGroup(StudyGroup group) {
    var total = 0;
    for (final deck in visibleDecksForGroup(group)) {
      total += memorizedCountFor(cardsForDeck(deck));
    }
    return total;
  }

  StudyCard? cardById(String id) {
    for (final card in cards) {
      if (card.id == id) return card;
    }
    return null;
  }

  Future<List<StudyCard>> _parseBuiltInCards() async {
    const loader = CsvCardLoader();
    final contents = await Future.wait([
      rootBundle.loadString('assets/data/kotoba-n5.csv'),
      rootBundle.loadString('assets/data/kotoba-pelajaran-26-50.csv'),
      rootBundle.loadString('assets/data/kanji-n5.csv'),
      rootBundle.loadString('assets/data/kanji-n4.csv'),
      rootBundle.loadString('assets/data/kotoba-n3.csv'),
      rootBundle.loadString('assets/data/kanji-n3.csv'),
    ]);
    return [
      ...loader.parse(
        content: contents[0],
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        sourceName: 'kotoba-n5.csv',
      ),
      ...loader.parse(
        content: contents[1],
        category: CardCategory.kotoba,
        level: CardLevel.n4,
        sourceName: 'kotoba-pelajaran-26-50.csv',
      ),
      ...loader.parse(
        content: contents[2],
        category: CardCategory.kanji,
        level: CardLevel.n5,
        sourceName: 'kanji-n5.csv',
      ),
      ...loader.parse(
        content: contents[3],
        category: CardCategory.kanji,
        level: CardLevel.n4,
        sourceName: 'kanji-n4.csv',
      ),
      ...loader.parse(
        content: contents[4],
        category: CardCategory.kotoba,
        level: CardLevel.n3,
        sourceName: 'kotoba-n3.csv',
      ),
      ...loader.parse(
        content: contents[5],
        category: CardCategory.kanji,
        level: CardLevel.n3,
        sourceName: 'kanji-n3.csv',
      ),
    ];
  }

  Future<File> _file() async =>
      storageFile ??
      File('${(await getApplicationDocumentsDirectory()).path}/jpnarabu.json');

  void _rebuildCards(List<StudyCard> base) {
    _invalidateCardCaches();
    builtInCardIds
      ..clear()
      ..addAll(base.map((card) => card.id));
    cards = [
      for (final card in base)
        if (!deletedBuiltInCardIds.contains(card.id))
          cardOverrides[card.id] ?? card,
      ...customCards,
    ];
  }

  Future<void> load() async {
    final base = await _parseBuiltInCards();
    customDecks.clear();
    customCards.clear();
    cardOverrides.clear();
    deletedBuiltInCardIds.clear();
    hiddenDeckIds.clear();
    groups.clear();
    final file = await _file();
    if (await file.exists()) {
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      customDecks.addAll(_objectList(data['customDecks'], StudyDeck.fromJson));
      customCards.addAll(_objectList(data['customCards'], StudyCard.fromJson));
      for (final card in _objectList(
        data['cardOverrides'],
        StudyCard.fromJson,
      )) {
        cardOverrides[card.id] = card;
      }
      deletedBuiltInCardIds.addAll(_stringList(data['deletedCardIds']));
      hiddenDeckIds.addAll(_stringList(data['hiddenDeckIds']));
      groups.addAll(_objectList(data['groups'], StudyGroup.fromJson));
      settings = UserSettings.fromJson(
        data['settings'] as Map<String, dynamic>,
      );
      streak = Streak.fromJson(data['streak'] as Map<String, dynamic>);
      progress
        ..clear()
        ..addEntries(
          (data['progress'] as List<dynamic>)
              .map(
                (item) => CardProgress.fromJson(item as Map<String, dynamic>),
              )
              .map((item) => MapEntry(item.cardId, item)),
        );
      history
        ..clear()
        ..addAll(
          (data['history'] as List<dynamic>).map(
            (item) => DailyLog.fromJson(item as Map<String, dynamic>),
          ),
        );
      lastBackupAt = data['lastBackupAt'] == null
          ? null
          : DateTime.parse(data['lastBackupAt'] as String);
    }
    _rebuildCards(base);
    notifyListeners();
  }

  Future<void> save() async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'settings': settings.toJson(),
        'progress': progress.values.map((item) => item.toJson()).toList(),
        'streak': streak.toJson(),
        'history': history.map((item) => item.toJson()).toList(),
        'lastBackupAt': lastBackupAt?.toIso8601String(),
        'customDecks': customDecks.map((item) => item.toJson()).toList(),
        'customCards': customCards.map((item) => item.toJson()).toList(),
        'cardOverrides': cardOverrides.values
            .map((item) => item.toJson())
            .toList(),
        'deletedCardIds': deletedBuiltInCardIds.toList(),
        'hiddenDeckIds': hiddenDeckIds.toList(),
        'groups': groups.map((item) => item.toJson()).toList(),
      }),
    );
    await temp.rename(file.path);
  }

  void requestSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      _saveTimer = null;
      unawaited(save());
    });
  }

  Future<void> flushSave() async {
    final timer = _saveTimer;
    if (timer == null) return;
    timer.cancel();
    _saveTimer = null;
    await save();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  CardProgress progressFor(String cardId) =>
      progress.putIfAbsent(cardId, () => CardProgress(cardId: cardId));

  List<StudyCard> deck(CardCategory category, CardLevel level) =>
      cardsForDeck(builtInDeck(category, level));

  int memorizedCountFor(Iterable<StudyCard> deckCards) =>
      deckCards.where((card) => progress[card.id]?.memorized ?? false).length;

  Future<StudyDeck> importDeck({
    required String name,
    required CardCategory category,
    required CardLevel level,
    required String csvContent,
    required String sourceName,
  }) async {
    final deck = _newImportDeck(name: name, category: category, level: level);
    final parsed = const CsvCardLoader().parse(
      content: csvContent,
      category: category,
      level: level,
      sourceName: sourceName,
      deckId: deck.id,
      idPrefix: deck.id,
    );
    await _addImportedDeck(deck, parsed);
    return deck;
  }

  Future<StudyDeck> importDeckFromCards({
    required String name,
    required CardCategory category,
    required CardLevel level,
    required List<StudyCard> cards,
  }) async {
    final deck = _newImportDeck(name: name, category: category, level: level);
    if (cards.isEmpty) {
      throw const FormatException('File CSV tidak berisi data.');
    }
    final parsed = [
      for (var index = 0; index < cards.length; index++)
        cards[index].copyWith(
          id: '${deck.id}-${(index + 1).toString().padLeft(4, '0')}',
          category: category,
          level: level,
          order: index + 1,
          deckId: deck.id,
        ),
    ];
    await _addImportedDeck(deck, parsed);
    return deck;
  }

  StudyDeck _newImportDeck({
    required String name,
    required CardCategory category,
    required CardLevel level,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Nama kategori tidak boleh kosong.');
    }
    final duplicate = [
      ..._builtInDecks,
      ...customDecks,
    ].any((deck) => deck.name.toLowerCase() == trimmed.toLowerCase());
    if (duplicate) {
      throw const FormatException('Nama kategori sudah digunakan.');
    }
    return StudyDeck(
      id: _newId('custom'),
      name: trimmed,
      category: category,
      level: level,
      isBuiltIn: false,
    );
  }

  Future<void> _addImportedDeck(StudyDeck deck, List<StudyCard> parsed) async {
    customDecks.add(deck);
    customCards.addAll(parsed);
    cards.addAll(parsed);
    _invalidateCardCaches();
    await save();
    notifyListeners();
  }

  Future<void> saveCard({
    required StudyDeck deck,
    StudyCard? original,
    required String front,
    required String reading,
    required String meaning,
    required String example,
  }) async {
    final trimmedFront = front.trim();
    final trimmedMeaning = meaning.trim();
    if (trimmedFront.isEmpty || trimmedMeaning.isEmpty) {
      throw const FormatException('Kata/kanji dan arti wajib diisi.');
    }
    final updated = original == null
        ? StudyCard(
            id: _newId('custom-${deck.id}'),
            category: deck.category,
            level: deck.level,
            front: trimmedFront,
            reading: reading.trim(),
            romaji: '',
            meaning: trimmedMeaning,
            example: example.trim(),
            order: _nextOrder(deck),
            deckId: deck.id,
          )
        : original.copyWith(
            category: deck.category,
            level: deck.level,
            front: trimmedFront,
            reading: reading.trim(),
            meaning: trimmedMeaning,
            example: example.trim(),
            deckId: deck.id,
          );
    if (original == null) {
      customCards.add(updated);
      cards.add(updated);
    } else {
      final customIndex = customCards.indexWhere(
        (card) => card.id == original.id,
      );
      if (customIndex >= 0) {
        customCards[customIndex] = updated;
      } else {
        cardOverrides[original.id] = updated;
      }
      final cardIndex = cards.indexWhere((card) => card.id == original.id);
      if (cardIndex >= 0) {
        cards[cardIndex] = updated;
      } else {
        cards.add(updated);
      }
    }
    _invalidateCardCaches();
    await save();
    notifyListeners();
  }

  Future<void> deleteCard(StudyCard card) async {
    final customIndex = customCards.indexWhere((item) => item.id == card.id);
    if (customIndex >= 0) {
      customCards.removeAt(customIndex);
    } else {
      deletedBuiltInCardIds.add(card.id);
    }
    cardOverrides.remove(card.id);
    cards.removeWhere((item) => item.id == card.id);
    _invalidateCardCaches();
    progress.remove(card.id);
    await save();
    notifyListeners();
  }

  Future<void> deleteDeck(StudyDeck deck) async {
    if (deck.isBuiltIn) {
      hiddenDeckIds.add(deck.id);
    } else {
      final ids = cardsForDeck(deck).map((card) => card.id).toSet();
      customDecks.removeWhere((item) => item.id == deck.id);
      customCards.removeWhere((card) => card.resolvedDeckId == deck.id);
      cardOverrides.removeWhere((id, _) => ids.contains(id));
      cards.removeWhere((card) => card.resolvedDeckId == deck.id);
      for (final id in ids) {
        progress.remove(id);
      }
      settings.lastFilters.remove(deck.id);
      settings.deckSchedulers.remove(deck.id);
      _removeDeckFromGroups(deck.id);
    }
    _invalidateCardCaches();
    await save();
    notifyListeners();
  }

  Future<void> restoreHiddenDecks() async {
    hiddenDeckIds.clear();
    await save();
    notifyListeners();
  }

  Future<StudyGroup> createGroup({
    required String name,
    String description = '',
    String? colorHex,
    List<String> deckIds = const [],
  }) async {
    final trimmed = _validateGroupName(name);
    final now = DateTime.now();
    final group = StudyGroup(
      id: _newId('group'),
      name: trimmed,
      description: description.trim(),
      colorHex: colorHex,
      deckIds: _validDeckIds(deckIds),
      createdAt: now,
      updatedAt: now,
    );
    groups.add(group);
    await save();
    notifyListeners();
    return group;
  }

  Future<void> updateGroup(
    StudyGroup group, {
    String? name,
    String? description,
    String? colorHex,
  }) async {
    final index = groups.indexWhere((item) => item.id == group.id);
    if (index < 0) return;
    final current = groups[index];
    final trimmed = name == null
        ? current.name
        : _validateGroupName(name, excludeId: current.id);
    groups[index] = current.copyWith(
      name: trimmed,
      description: description?.trim(),
      colorHex: colorHex,
      updatedAt: DateTime.now(),
    );
    await save();
    notifyListeners();
  }

  Future<void> deleteGroup(StudyGroup group) async {
    groups.removeWhere((item) => item.id == group.id);
    await save();
    notifyListeners();
  }

  Future<void> addDecksToGroup(
    StudyGroup group,
    Iterable<String> deckIds,
  ) async {
    final index = groups.indexWhere((item) => item.id == group.id);
    if (index < 0) return;
    final current = groups[index];
    final merged = <String>{...current.deckIds, ..._validDeckIds(deckIds)};
    if (merged.length == current.deckIds.length) return;
    groups[index] = current.copyWith(
      deckIds: merged.toList(),
      updatedAt: DateTime.now(),
    );
    await save();
    notifyListeners();
  }

  Future<void> removeDeckFromGroup(StudyGroup group, String deckId) async {
    final index = groups.indexWhere((item) => item.id == group.id);
    if (index < 0) return;
    final current = groups[index];
    if (!current.deckIds.contains(deckId)) return;
    groups[index] = current.copyWith(
      deckIds: [...current.deckIds]..remove(deckId),
      updatedAt: DateTime.now(),
    );
    await save();
    notifyListeners();
  }

  String _validateGroupName(String name, {String? excludeId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Nama grup tidak boleh kosong.');
    }
    final duplicate = groups.any(
      (group) =>
          group.id != excludeId &&
          group.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      throw const FormatException('Nama grup sudah digunakan.');
    }
    return trimmed;
  }

  List<String> _validDeckIds(Iterable<String> deckIds) {
    final result = <String>[];
    for (final id in deckIds) {
      if (result.contains(id)) continue;
      if (deckById(id) == null) continue;
      result.add(id);
    }
    return result;
  }

  void _removeDeckFromGroups(String deckId) {
    for (var i = 0; i < groups.length; i++) {
      final group = groups[i];
      if (!group.deckIds.contains(deckId)) continue;
      groups[i] = group.copyWith(
        deckIds: [...group.deckIds]..removeWhere((id) => id == deckId),
        updatedAt: DateTime.now(),
      );
    }
  }

  int _nextOrder(StudyDeck deck) {
    var highest = 0;
    for (final card in cardsForDeck(deck)) {
      if (card.order > highest) highest = card.order;
    }
    return highest + 1;
  }

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-'
      '${Random().nextInt(1 << 31)}';

  void recordCard(StudyCard card) {
    final item = progressFor(card.id);
    final reviewedAt = DateTime.now();
    item.timesSeen++;
    item.lastSeen = reviewedAt;
    final sink = gateDeltaSink;
    if (sink != null) {
      sink(
        GateProgressDelta(
          id: _newId('delta'),
          cardId: card.id,
          deckId: card.resolvedDeckId,
          mode: SchedulerMode.manual,
          memorized: item.memorized,
          difficult: item.difficult,
          reviewedAt: reviewedAt,
        ),
      );
    } else {
      _recordActivity(cards: 1);
    }
    notifyListeners();
  }

  FsrsSchedulerService get _fsrs =>
      FsrsSchedulerService(desiredRetention: settings.fsrsDesiredRetention);

  SchedulerMode schedulerModeFor(String deckId) =>
      settings.schedulerModeFor(deckId);

  Future<void> setSchedulerMode(String deckId, SchedulerMode mode) async {
    if (settings.schedulerModeFor(deckId) == mode) return;
    settings.deckSchedulers[deckId] = mode;
    await save();
    notifyListeners();
  }

  List<StudyCard> dueCardsForDeck(StudyDeck deck, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final service = _fsrs;
    final newCards = <StudyCard>[];
    final dueCards = <({StudyCard card, DateTime due})>[];
    var introducedToday = 0;
    for (final card in cardsForDeck(deck)) {
      final item = progress[card.id];
      if (item == null || item.isNewForFsrs) {
        newCards.add(card);
        continue;
      }
      if (item.fsrsIntroducedAt != null &&
          _isSameDay(item.fsrsIntroducedAt!.toLocal(), current.toLocal())) {
        introducedToday++;
      }
      if (service.isDue(item, current)) {
        dueCards.add((card: card, due: item.fsrsDue ?? current));
      }
    }
    dueCards.sort((a, b) => a.due.compareTo(b.due));
    final remainingNew = settings.fsrsNewCardsPerDay <= 0
        ? newCards.length
        : max(0, settings.fsrsNewCardsPerDay - introducedToday);
    newCards.sort((a, b) => a.order.compareTo(b.order));
    return [
      for (final entry in dueCards) entry.card,
      ...newCards.take(remainingNew),
    ];
  }

  ({int due, int newCards}) queueCountsForDeck(
    StudyDeck deck, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final service = _fsrs;
    var due = 0;
    var newCards = 0;
    var introducedToday = 0;
    for (final card in cardsForDeck(deck)) {
      final item = progress[card.id];
      if (item == null || item.isNewForFsrs) {
        newCards++;
        continue;
      }
      if (item.fsrsIntroducedAt != null &&
          _isSameDay(item.fsrsIntroducedAt!.toLocal(), current.toLocal())) {
        introducedToday++;
      }
      if (service.isDue(item, current)) due++;
    }
    final remainingNew = settings.fsrsNewCardsPerDay <= 0
        ? newCards
        : max(0, settings.fsrsNewCardsPerDay - introducedToday);
    return (due: due, newCards: min(newCards, remainingNew));
  }

  Future<void> reviewCard(
    StudyCard card,
    ReviewRating rating, {
    DateTime? now,
  }) async {
    final reviewedAt = now ?? DateTime.now();
    final item = progressFor(card.id);
    _fsrs.review(item, rating, now: reviewedAt);
    item.timesSeen++;
    item.lastSeen = reviewedAt;
    item.memorized = _fsrs.isGraduated(item);
    item.difficult = rating == ReviewRating.again;
    final sink = gateDeltaSink;
    if (sink != null) {
      sink(
        GateProgressDelta(
          id: _newId('delta'),
          cardId: card.id,
          deckId: card.resolvedDeckId,
          mode: SchedulerMode.fsrs,
          rating: rating.name,
          reviewedAt: reviewedAt,
        ),
      );
    } else {
      _recordActivity(cards: 1);
      await save();
    }
    notifyListeners();
  }

  Future<void> applyGateDeltas(List<GateProgressDelta> deltas) async {
    if (deltas.isEmpty) return;
    var changed = false;
    for (final delta in deltas) {
      final card = cardById(delta.cardId);
      if (card == null) continue;
      final item = progressFor(card.id);
      if (delta.mode == SchedulerMode.fsrs) {
        final rating = _ratingByName(delta.rating);
        if (rating == null) continue;
        _fsrs.review(item, rating, now: delta.reviewedAt);
        item.timesSeen++;
        item.lastSeen = delta.reviewedAt.toLocal();
        item.memorized = _fsrs.isGraduated(item);
        item.difficult = rating == ReviewRating.again;
      } else {
        item.timesSeen++;
        item.lastSeen = delta.reviewedAt.toLocal();
        if (delta.memorized != null) {
          item.memorized = delta.memorized!;
          if (item.memorized) item.difficult = false;
        }
        if (delta.difficult != null) {
          item.difficult = delta.difficult!;
        }
      }
      _recordActivity(cards: 1, at: delta.reviewedAt);
      changed = true;
    }
    if (!changed) return;
    await save();
    notifyListeners();
  }

  ReviewRating? _ratingByName(String? name) {
    for (final rating in ReviewRating.values) {
      if (rating.name == name) return rating;
    }
    return null;
  }

  DateTime previewDueFor(StudyCard card, ReviewRating rating) {
    final item = progress[card.id] ?? CardProgress(cardId: card.id);
    return _fsrs.previewDue(item, rating);
  }

  void _recordActivity({int cards = 0, DateTime? at}) {
    final today = at ?? DateTime.now();
    final key = DateTime(today.year, today.month, today.day);
    final log = history.firstWhere(
      (item) => _isSameDay(item.date, key),
      orElse: () {
        final value = DailyLog(date: key);
        history.add(value);
        return value;
      },
    );
    log.cards += cards;
    _updateStreak(key);
  }

  void _updateStreak(DateTime today) {
    final target = settings.dailyTarget;
    final log = history.firstWhere((item) => _isSameDay(item.date, today));
    if (log.total <= 0) return;
    if (settings.dailyTargetEnabled && log.total < target) return;
    if (_isSameDay(streak.lastCompleted, today)) return;
    final yesterday = today.subtract(const Duration(days: 1));
    streak.current = _isSameDay(streak.lastCompleted, yesterday)
        ? streak.current + 1
        : 1;
    streak.longest = streak.current > streak.longest
        ? streak.current
        : streak.longest;
    streak.lastCompleted = today;
  }

  bool _isSameDay(DateTime? first, DateTime second) =>
      first != null &&
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  int activityToday() {
    final today = DateTime.now();
    return history
        .where(
          (item) =>
              item.date.year == today.year &&
              item.date.month == today.month &&
              item.date.day == today.day,
        )
        .fold(0, (sum, item) => sum + item.total);
  }

  Future<void> applyBackup(BackupData backup) async {
    customDecks
      ..clear()
      ..addAll(backup.customDecks);
    customCards
      ..clear()
      ..addAll(backup.customCards);
    cardOverrides
      ..clear()
      ..addEntries(backup.cardOverrides.map((card) => MapEntry(card.id, card)));
    deletedBuiltInCardIds
      ..clear()
      ..addAll(backup.deletedCardIds);
    hiddenDeckIds
      ..clear()
      ..addAll(backup.hiddenDeckIds);
    final knownDeckIds = <String>{
      ..._builtInDecks.map((deck) => deck.id),
      ...customDecks.map((deck) => deck.id),
    };
    groups
      ..clear()
      ..addAll(
        backup.groups.map(
          (group) => group.deckIds.every(knownDeckIds.contains)
              ? group
              : group.copyWith(
                  deckIds: group.deckIds.where(knownDeckIds.contains).toList(),
                  updatedAt: DateTime.now(),
                ),
        ),
      );
    _rebuildCards(await _parseBuiltInCards());
    final known = cards.map((card) => card.id).toSet();
    progress
      ..clear()
      ..addEntries(
        backup.progress
            .where((item) => known.contains(item.cardId))
            .map((item) => MapEntry(item.cardId, item)),
      );
    settings = backup.settings;
    streak = backup.streak;
    history
      ..clear()
      ..addAll(backup.history);
    lastBackupAt = backup.exportedAt;
    await save();
    notifyListeners();
  }

  Future<void> reset({CardCategory? category, CardLevel? level}) async {
    final ids = cards
        .where(
          (card) =>
              category == null ||
              (card.category == category &&
                  (level == null || card.level == level)),
        )
        .map((card) => card.id)
        .toSet();
    progress.removeWhere((key, _) => ids.contains(key));
    await save();
    notifyListeners();
  }
}

List<T> _objectList<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return <T>[];
  return [
    for (final item in value)
      if (item is Map) parse(Map<String, dynamic>.from(item)),
  ];
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}
