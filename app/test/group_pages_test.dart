import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:jpnarabu_app/core/theme/app_theme.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart' show StudyGroup;
import 'package:jpnarabu_app/presentation/pages/group_detail_page.dart';
import 'package:jpnarabu_app/presentation/pages/groups_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('daftar grup menampilkan grup dan statistik deck', (
    WidgetTester tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('rilearn-group-list-');
    final file = File('${dir.path}/rilearn.json');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final store = StudyStore(storageFile: file);
    await tester.runAsync(() async {
      await store.load();
      await store.createGroup(
        name: 'Bahasa Jepang',
        deckIds: const ['kotoba-n5', 'kanji-n5'],
      );
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: MaterialApp(theme: AppTheme.dark(), home: const GroupsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bahasa Jepang'), findsOneWidget);
    expect(find.textContaining('2 deck'), findsOneWidget);
  });

  testWidgets('detail grup menampilkan deck anggota', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final dir = Directory.systemTemp.createTempSync('rilearn-group-detail-');
    final file = File('${dir.path}/rilearn.json');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final store = StudyStore(storageFile: file);
    late final StudyGroup group;
    await tester.runAsync(() async {
      await store.load();
      group = await store.createGroup(
        name: 'Bahasa Jepang',
        deckIds: const ['kotoba-n5', 'kanji-n5'],
      );
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: GroupDetailPage(groupId: group.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Deck di grup'), findsOneWidget);
    expect(find.text('Kotoba N5'), findsOneWidget);
    expect(find.text('Kanji N5'), findsOneWidget);
  });
}
