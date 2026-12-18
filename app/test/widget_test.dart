import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:jpnarabu_app/core/theme/app_theme.dart' as app_theme;
import 'package:jpnarabu_app/data/repositories/onboarding_repository.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';
import 'package:jpnarabu_app/main.dart';
import 'package:jpnarabu_app/presentation/pages/blocker_settings_page.dart';
import 'package:jpnarabu_app/presentation/pages/dashboard_page.dart';
import 'package:jpnarabu_app/presentation/pages/onboarding_page.dart';

void main() {
  testWidgets(
    'onboarding menampilkan logo, mengisi nama, lalu membuka dashboard',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      const blockerChannel = MethodChannel('rilearn/blocker');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        blockerChannel,
        (call) async => null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(blockerChannel, null),
      );

      await tester.pumpWidget(const MyApp());

      expect(
        find.byWidgetPredicate(
          (widget) => widget is Image && widget.semanticLabel == 'Logo RiLearn',
        ),
        findsOneWidget,
      );
      expect(find.text('RiLearn'), findsOneWidget);
      expect(find.textContaining('Belajar bahasa Jepang'), findsOneWidget);
      expect(find.byTooltip('Kembali'), findsNothing);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      expect(find.text('Siapa nama panggilanmu?'), findsOneWidget);
      expect(find.byTooltip('Kembali'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      expect(find.text('Siapa nama panggilanmu?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Fahri');
      await tester.pump();

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      expect(find.text('Gerbang Hafalan (opsional)'), findsOneWidget);
      expect(find.text('Mulai belajar'), findsOneWidget);
      expect(find.text('Atur Gerbang (opsional)'), findsOneWidget);

      await tester.tap(find.text('Atur Gerbang (opsional)'));
      await tester.pumpAndSettle();
      expect(find.byType(BlockerSettingsPage), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Mulai belajar'), findsOneWidget);

      await tester.tap(find.text('Mulai belajar'));
      await tester.pumpAndSettle();
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.text('Halo, Fahri'), findsOneWidget);
      expect(find.text('Lupa method belajar? Klik disini'), findsNothing);
    },
  );

  testWidgets('onboarding bisa kembali ke langkah sebelumnya', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Siapa nama panggilanmu?'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

    expect(find.text('RiLearn'), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);
    expect(find.byTooltip('Kembali'), findsNothing);
  });

  testWidgets('onboarding bisa melewati gerbang dan tidak tampil lagi', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = StudyStore();
    await tester.pumpWidget(MyApp(store: store));
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Fahri');
    await tester.pump();
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Gerbang Hafalan (opsional)'), findsOneWidget);
    await tester.tap(find.text('Mulai belajar'));
    await tester.pumpAndSettle();

    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.text('Halo, Fahri'), findsOneWidget);
    expect(store.settings.nickname, 'Fahri');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MyApp(key: const ValueKey('restart'), store: store),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsNothing);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('onboarding tampil rapi di tema terang dan gelap', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = StudyStore();
    for (final theme in [
      app_theme.AppTheme.light(),
      app_theme.AppTheme.dark(),
    ]) {
      await tester.pumpWidget(
        ChangeNotifierProvider<StudyStore>.value(
          value: store,
          child: MaterialApp(
            theme: theme,
            home: OnboardingPage(onCompleted: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RiLearn'), findsOneWidget);
      expect(find.text('Lanjut'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('tema dapat diubah tanpa restart aplikasi', (
    WidgetTester tester,
  ) async {
    final repository = InMemoryOnboardingRepository()..complete();
    final store = StudyStore();
    await tester.pumpWidget(
      MyApp(onboardingRepository: repository, store: store),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Buka pengaturan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Gunakan tema gelap'), findsOneWidget);
  });

  testWidgets('pengaturan menampilkan tentang aplikasi dan credit', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = InMemoryOnboardingRepository()..complete();
    final store = StudyStore();
    await tester.pumpWidget(
      MyApp(onboardingRepository: repository, store: store),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Buka pengaturan'));
    await tester.pumpAndSettle();

    expect(find.text('Tentang aplikasi'), findsOneWidget);
    expect(find.text('Dibuat oleh Xymizu / Arif M Fahri'), findsOneWidget);
  });

  testWidgets('dashboard memperbarui progress saat store berubah', (
    WidgetTester tester,
  ) async {
    final store = StudyStore();
    store.cards = [
      const StudyCard(
        id: 'kotoba-n5-0001',
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        front: '勉強',
        reading: 'べんきょう',
        romaji: 'benkyou',
        meaning: 'belajar',
        example: '',
        order: 1,
      ),
    ];

    await tester.pumpWidget(
      ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: const MaterialApp(home: DashboardPage()),
      ),
    );
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('0 kartu sudah hafal'), findsOneWidget);

    store.progressFor(store.cards.single.id).memorized = true;
    store.notifyListeners();
    await tester.pump();

    expect(find.text('100%'), findsOneWidget);
    expect(find.text('1 kartu sudah hafal'), findsOneWidget);
  });
}
