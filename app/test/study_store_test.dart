import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';

final _createdDirs = <Directory>[];

File _storage(String name) {
  final dir = Directory.systemTemp.createTempSync('rilearn-$name-');
  _createdDirs.add(dir);
  return File('${dir.path}/rilearn.json');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    for (final dir in _createdDirs) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
    _createdDirs.clear();
  });

  test(
    'target harian tercapai menaikkan streak dan menyimpan progres',
    () async {
      final file = _storage('store');
      addTearDown(() async {
        if (await file.exists()) await file.delete();
      });
      final store = StudyStore(storageFile: file)
        ..settings.dailyTarget = 2
        ..cards = [
          const StudyCard(
            id: 'test-1',
            category: CardCategory.kotoba,
            level: CardLevel.n5,
            front: '猫',
            reading: 'ねこ',
            romaji: 'a',
            meaning: 'kucing',
            example: '',
            order: 1,
          ),
        ];
      var changes = 0;
      store.addListener(() => changes++);

      store.recordCard(store.cards.single);
      store.recordCard(store.cards.single);
      expect(store.activityToday(), 2);
      expect(changes, 2);
      expect(store.memorizedCountFor(store.cards), 0);
      expect(store.streak.current, 1);
      expect(store.streak.longest, 1);

      store.progressFor('test-1').memorized = true;
      store.progressFor('stale-card').memorized = true;
      expect(store.memorizedCountFor(store.cards), 1);

      await store.save();
      final restored = StudyStore(storageFile: file)..cards = store.cards;
      await restored.load();
      expect(restored.progressFor('test-1').timesSeen, 2);
      expect(restored.streak.current, 1);
    },
  );

  test('importDeck membuat kategori kustom beserta kartunya', () async {
    final file = _storage('import');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = StudyStore(storageFile: file);

    final deck = await store.importDeck(
      name: 'Kotoba Bab 1',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      csvContent: '猫 (ねこ),kucing\n犬 (いぬ),anjing\n',
      sourceName: 'bab1.csv',
    );

    expect(deck.isBuiltIn, isFalse);
    expect(store.customDecks.single.id, deck.id);
    final cards = store.cardsForDeck(deck);
    expect(cards, hasLength(2));
    expect(cards.first.deckId, deck.id);
    expect(cards.first.resolvedDeckId, deck.id);
    expect(cards.first.id, '${deck.id}-0001');
    expect(cards.last.id, '${deck.id}-0002');
    expect(store.visibleDecks, contains(deck));

    expect(
      () => store.importDeck(
        name: 'kotoba bab 1',
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        csvContent: '猫 (ねこ),kucing\n',
        sourceName: 'bab1.csv',
      ),
      throwsFormatException,
    );

    final reloaded = StudyStore(storageFile: file);
    await reloaded.load();
    expect(reloaded.customDecks.single.name, 'Kotoba Bab 1');
    expect(reloaded.cardsForDeck(reloaded.customDecks.single), hasLength(2));
  });

  test(
    'importDeckFromCards memakai hasil parse tanpa membaca CSV ulang',
    () async {
      final file = _storage('cards-import');
      addTearDown(() async {
        if (await file.exists()) await file.delete();
      });
      final store = StudyStore(storageFile: file);
      final parsed = [
        const StudyCard(
          id: 'kotoba-n5-0001',
          category: CardCategory.kotoba,
          level: CardLevel.n5,
          front: '猫',
          reading: 'ねこ',
          romaji: '',
          meaning: 'kucing',
          example: '',
          order: 1,
        ),
        const StudyCard(
          id: 'kotoba-n5-0002',
          category: CardCategory.kotoba,
          level: CardLevel.n5,
          front: '犬',
          reading: 'いぬ',
          romaji: '',
          meaning: 'anjing',
          example: '',
          order: 2,
        ),
      ];

      final deck = await store.importDeckFromCards(
        name: 'Kotoba Bab 2',
        category: CardCategory.kanji,
        level: CardLevel.n4,
        cards: parsed,
      );

      final cards = store.cardsForDeck(deck);
      expect(cards, hasLength(2));
      expect(cards.first.id, '${deck.id}-0001');
      expect(cards.last.id, '${deck.id}-0002');
      expect(cards.first.deckId, deck.id);
      expect(cards.first.category, CardCategory.kanji);
      expect(cards.first.level, CardLevel.n4);
      expect(cards.first.resolvedDeckId, deck.id);
      expect(parsed.first.id, 'kotoba-n5-0001');

      Object? emptyError;
      try {
        await store.importDeckFromCards(
          name: 'Kotoba Kosong',
          category: CardCategory.kotoba,
          level: CardLevel.n5,
          cards: const [],
        );
      } on Object catch (error) {
        emptyError = error;
      }
      expect(emptyError, isA<FormatException>());
      expect(
        store.customDecks.any((item) => item.name == 'Kotoba Kosong'),
        isFalse,
      );

      final reloaded = StudyStore(storageFile: file);
      await reloaded.load();
      expect(reloaded.cardsForDeck(reloaded.customDecks.single), hasLength(2));
    },
  );

  test('edit dan hapus kartu bawaan memakai override tanpa ubah CSV', () async {
    final file = _storage('override');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = StudyStore(storageFile: file);
    await store.load();
    final deck = store.builtInDecks.first;
    final original = store.cardsForDeck(deck).first;

    await store.saveCard(
      deck: deck,
      original: original,
      front: '変更',
      reading: 'へんこう',
      meaning: 'ubah',
      example: '',
    );

    expect(store.cardById(original.id)?.front, '変更');
    expect(store.customCards, isEmpty);
    expect(store.cardOverrides[original.id]?.front, '変更');

    await store.deleteCard(store.cardById(original.id)!);
    expect(store.cardById(original.id), isNull);
    expect(store.deletedBuiltInCardIds, contains(original.id));

    final restored = StudyStore(storageFile: file);
    await restored.load();
    expect(restored.cardById(original.id), isNull);
  });

  test('tambah kartu ke deck bawaan tersimpan setelah reload', () async {
    final file = _storage('add-builtin');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = StudyStore(storageFile: file);
    await store.load();
    final deck = store.builtInDecks.first;

    await store.saveCard(
      deck: deck,
      front: '追加',
      reading: 'ついか',
      meaning: 'tambahan',
      example: '',
    );

    final added = store.cardsForDeck(deck).last;
    expect(added.front, '追加');
    expect(added.deckId, deck.id);
    expect(store.customCards, contains(added));

    final reloaded = StudyStore(storageFile: file);
    await reloaded.load();
    expect(
      reloaded.cardsForDeck(deck).any((card) => card.front == '追加'),
      isTrue,
    );
  });

  test(
    'hapus kategori bawaan menyembunyikan, kategori kustom permanen',
    () async {
      final file = _storage('delete-deck');
      addTearDown(() async {
        if (await file.exists()) await file.delete();
      });
      final store = StudyStore(storageFile: file);
      await store.load();
      final builtIn = store.builtInDecks.first;

      await store.deleteDeck(builtIn);
      expect(store.hiddenDeckIds, contains(builtIn.id));
      expect(store.visibleDecks.any((deck) => deck.id == builtIn.id), isFalse);
      expect(
        store.visibleCards.any((card) => card.resolvedDeckId == builtIn.id),
        isFalse,
      );

      await store.restoreHiddenDecks();
      expect(store.hiddenDeckIds, isEmpty);
      expect(store.visibleDecks.any((deck) => deck.id == builtIn.id), isTrue);

      final custom = await store.importDeck(
        name: 'Kotoba Hapus',
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        csvContent: '猫 (ねこ),kucing\n',
        sourceName: 'hapus.csv',
      );
      final card = store.cardsForDeck(custom).single;
      store.progressFor(card.id).memorized = true;

      await store.deleteDeck(custom);
      expect(store.deckById(custom.id), isNull);
      expect(store.customDecks, isEmpty);
      expect(store.cardsForDeck(custom), isEmpty);
      expect(store.progress.containsKey(card.id), isFalse);
    },
  );

  test('CRUD grup deck dan pembersihan referensi deck', () async {
    final file = _storage('group');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = StudyStore(storageFile: file);
    await store.load();
    final kotoba = store.builtInDecks.firstWhere(
      (deck) => deck.id == 'kotoba-n5',
    );
    final kanji = store.builtInDecks.firstWhere(
      (deck) => deck.id == 'kanji-n5',
    );

    final group = await store.createGroup(
      name: 'Bahasa Jepang',
      deckIds: [kotoba.id, kanji.id],
    );
    expect(store.groups.single.id, group.id);
    expect(store.decksForGroup(group), hasLength(2));
    expect(
      store.cardCountForGroup(group),
      store.cardsForDeck(kotoba).length + store.cardsForDeck(kanji).length,
    );

    expect(
      () => store.createGroup(name: 'bahasa jepang'),
      throwsFormatException,
    );
    expect(() => store.createGroup(name: '   '), throwsFormatException);

    await store.updateGroup(group, name: 'Bahasa Jepang Dasar');
    expect(store.groupById(group.id)?.name, 'Bahasa Jepang Dasar');

    final before = store.groupById(group.id)!.deckIds.length;
    await store.addDecksToGroup(store.groupById(group.id)!, [kotoba.id]);
    expect(store.groupById(group.id)!.deckIds.length, before);

    final card = store.cardsForDeck(kotoba).first;
    store.progressFor(card.id).memorized = true;
    expect(store.memorizedCountForGroup(store.groupById(group.id)!), 1);

    final reloaded = StudyStore(storageFile: file);
    await reloaded.load();
    expect(reloaded.groupById(group.id)?.name, 'Bahasa Jepang Dasar');

    final custom = await reloaded.importDeck(
      name: 'Deck Grup',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      csvContent: '猫 (ねこ),kucing\n',
      sourceName: 'grup.csv',
    );
    await reloaded.addDecksToGroup(reloaded.groupById(group.id)!, [custom.id]);
    expect(reloaded.groupById(group.id)!.deckIds, contains(custom.id));

    await reloaded.deleteDeck(custom);
    expect(reloaded.groupById(group.id)!.deckIds, isNot(contains(custom.id)));

    await reloaded.deleteGroup(reloaded.groupById(group.id)!);
    expect(reloaded.groups, isEmpty);
  });

  test('applyBackup membuang deckId tak dikenal dari grup', () async {
    final file = _storage('group-backup');
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    final store = StudyStore(storageFile: file);
    await store.load();

    await store.applyBackup(
      BackupData(
        exportedAt: DateTime(2026, 11, 7),
        settings: UserSettings(),
        progress: const [],
        streak: Streak(),
        history: const [],
        groups: [
          StudyGroup(
            id: 'group-1',
            name: 'Bahasa Jepang',
            deckIds: const ['kotoba-n5', 'deck-tidak-ada'],
            createdAt: DateTime(2026, 11, 7),
            updatedAt: DateTime(2026, 11, 7),
          ),
        ],
      ),
    );

    expect(store.groups.single.deckIds, ['kotoba-n5']);
  });

  test('load memakai backup saat file utama rusak', () async {
    final file = _storage('corrupt');
    addTearDown(() async {
      for (final path in [
        file.path,
        '${file.path}.bak',
        '${file.path}.corrupt',
      ]) {
        final item = File(path);
        if (await item.exists()) await item.delete();
      }
    });
    final store = StudyStore(storageFile: file)
      ..settings.nickname = 'versi-lama'
      ..settings.dailyTarget = 7;
    await store.load();
    await store.save();
    store.settings.nickname = 'versi-baru';
    await store.save();
    await file.writeAsString('{rusak');

    final restored = StudyStore(storageFile: file);
    await restored.load();

    expect(restored.settings.nickname, 'versi-lama');
    expect(restored.settings.dailyTarget, 7);
    expect(await File('${file.path}.corrupt').exists(), isTrue);
  });

  test('load memakai backup saat field file utama rusak', () async {
    final file = _storage('badfield');
    addTearDown(() async {
      for (final path in [
        file.path,
        '${file.path}.bak',
        '${file.path}.corrupt',
      ]) {
        final item = File(path);
        if (await item.exists()) await item.delete();
      }
    });
    final store = StudyStore(storageFile: file)
      ..settings.nickname = 'aman'
      ..settings.dailyTarget = 5;
    await store.load();
    await store.save();
    store.settings.nickname = 'baru';
    await store.save();
    await file.writeAsString('{"settings": "bukan map"}');

    final restored = StudyStore(storageFile: file);
    await restored.load();

    expect(restored.settings.nickname, 'aman');
    expect(restored.settings.dailyTarget, 5);
  });

  test('save bersamaan tetap menghasilkan file JSON valid', () async {
    final file = _storage('race');
    addTearDown(() async {
      for (final path in [file.path, '${file.path}.bak']) {
        final item = File(path);
        if (await item.exists()) await item.delete();
      }
    });
    final store = StudyStore(storageFile: file)
      ..settings.nickname = 'awal'
      ..settings.dailyTarget = 3;
    await store.load();
    final saves = <Future<void>>[];
    for (var i = 0; i < 20; i++) {
      store.settings.nickname = 'nama-$i';
      saves.add(store.save());
    }
    await Future.wait(saves);

    final restored = StudyStore(storageFile: file);
    await restored.load();
    expect(restored.cards, isNotEmpty);
    expect(restored.settings.nickname, 'nama-19');
  });

  test('load tanpa backup memindahkan file rusak dan mulai bersih', () async {
    final file = _storage('no-backup');
    await file.writeAsString('{rusak');

    final store = StudyStore(storageFile: file);
    await store.load();

    expect(store.settings.nickname, isNull);
    expect(store.cards, hasLength(5083));
    expect(await File('${file.path}.corrupt').exists(), isTrue);
  });

  test('load memulai bersih saat file utama dan backup sama-sama rusak', () async {
    final file = _storage('both-corrupt');
    await file.writeAsString('{rusak');
    await File('${file.path}.bak').writeAsString('{juga rusak');

    final store = StudyStore(storageFile: file);
    await store.load();

    expect(store.settings.nickname, isNull);
    expect(store.cards, hasLength(5083));
    expect(await File('${file.path}.corrupt').exists(), isTrue);
  });

  test('kartu deck impor disimpan di decks/<deckId>.json', () async {
    final file = _storage('deck-file');
    final store = StudyStore(storageFile: file);
    await store.load();

    final deck = await store.importDeck(
      name: 'Kotoba File',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      csvContent: '猫 (ねこ),kucing\n犬 (いぬ),anjing\n',
      sourceName: 'file.csv',
    );
    final deckFile = File('${file.parent.path}/decks/${deck.id}.json');
    expect(await deckFile.exists(), isTrue);
    final mainJson =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(mainJson.containsKey('customCards'), isFalse);

    final restored = StudyStore(storageFile: file);
    await restored.load();
    expect(restored.cardsForDeck(restored.customDecks.single), hasLength(2));

    await restored.deleteDeck(restored.customDecks.single);
    expect(await deckFile.exists(), isFalse);
  });

  test('migrasi customCards lama ke file deck dan membuat backup', () async {
    final file = _storage('migrate');
    final store = StudyStore(storageFile: file);
    await store.load();
    final deck = await store.importDeck(
      name: 'Kotoba Lama',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      csvContent: '猫 (ねこ),kucing\n犬 (いぬ),anjing\n',
      sourceName: 'lama.csv',
    );
    final deckFile = File('${file.parent.path}/decks/${deck.id}.json');
    final mainJson =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    mainJson['customCards'] = store.customCards
        .map((card) => card.toJson())
        .toList();
    await file.writeAsString(jsonEncode(mainJson));
    await deckFile.delete();

    final restored = StudyStore(storageFile: file);
    await restored.load();

    expect(restored.cardsForDeck(restored.customDecks.single), hasLength(2));
    expect(await deckFile.exists(), isTrue);
    final migrated =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(migrated.containsKey('customCards'), isFalse);
    final entries = file.parent
        .listSync()
        .map((entry) => entry.path.split(Platform.pathSeparator).last);
    expect(entries.any((name) => name.contains('.pre-decks-')), isTrue);
  });

  test('file deck rusak atau hilang tidak menggagalkan startup', () async {
    final file = _storage('deck-corrupt');
    final store = StudyStore(storageFile: file);
    await store.load();
    final deck = await store.importDeck(
      name: 'Kotoba Rapuh',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      csvContent: '猫 (ねこ),kucing\n',
      sourceName: 'rapuh.csv',
    );
    final deckFile = File('${file.parent.path}/decks/${deck.id}.json');
    await deckFile.writeAsString('{rusak');

    final corrupted = StudyStore(storageFile: file);
    await corrupted.load();
    expect(corrupted.customDecks.single.id, deck.id);
    expect(corrupted.cardsForDeck(corrupted.customDecks.single), isEmpty);
    expect(await File('${deckFile.path}.corrupt').exists(), isTrue);

    final missing = StudyStore(storageFile: file);
    await missing.load();
    expect(missing.customDecks.single.id, deck.id);
    expect(missing.cardsForDeck(missing.customDecks.single), isEmpty);
  });

  test('applyBackup membuat backup otomatis dan menulis ulang file deck', () async {
    final file = _storage('restore');
    final store = StudyStore(storageFile: file);
    await store.load();
    final oldDeck = await store.importDeck(
      name: 'Kotoba Lama',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      csvContent: '猫 (ねこ),kucing\n',
      sourceName: 'lama.csv',
    );
    final oldFile = File('${file.parent.path}/decks/${oldDeck.id}.json');
    expect(await oldFile.exists(), isTrue);

    const restoredDeck = StudyDeck(
      id: 'custom-restored',
      name: 'Kotoba Pulih',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      isBuiltIn: false,
    );
    const restoredCard = StudyCard(
      id: 'custom-restored-0001',
      category: CardCategory.kotoba,
      level: CardLevel.n5,
      front: '猫',
      reading: 'ねこ',
      romaji: '',
      meaning: 'kucing',
      example: '',
      order: 1,
      deckId: 'custom-restored',
    );
    await store.applyBackup(
      BackupData(
        exportedAt: DateTime(2026, 1, 1),
        settings: UserSettings()..nickname = 'pulih',
        progress: const [],
        streak: Streak(),
        history: const [],
        customDecks: const [restoredDeck],
        customCards: const [restoredCard],
      ),
    );

    expect(await oldFile.exists(), isFalse);
    expect(
      await File('${file.parent.path}/decks/custom-restored.json').exists(),
      isTrue,
    );
    final backups = Directory('${file.parent.path}/backups')
        .listSync()
        .whereType<File>()
        .toList();
    expect(backups, hasLength(1));
    final autoBackup =
        jsonDecode(await backups.single.readAsString()) as Map<String, dynamic>;
    expect((autoBackup['customDecks'] as List).single['name'], 'Kotoba Lama');

    final restored = StudyStore(storageFile: file);
    await restored.load();
    expect(restored.settings.nickname, 'pulih');
    expect(restored.cardsForDeck(restored.customDecks.single), hasLength(1));
  });
}
