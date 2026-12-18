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
    final file = File(
      '${Directory.systemTemp.path}/jpnarabu-group-widget-test.json',
    );
    addTearDown(() async {
      if (await file.exists()) await file.delete();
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

    final file = File(
      '${Directory.systemTemp.path}/jpnarabu-group-detail-widget-test.json',
    );
    addTearDown(() async {
      if (await file.exists()) await file.delete();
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
