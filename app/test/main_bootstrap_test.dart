import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/core/widgets/app_loading.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/main.dart';
import 'package:jpnarabu_app/presentation/pages/onboarding_page.dart';

void _setPhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('bootstrap menampilkan splash branded lalu masuk ke aplikasi', (
    tester,
  ) async {
    _setPhoneSize(tester);
    final storeCompleter = Completer<StudyStore>();

    await tester.pumpWidget(
      BootstrapApp(storeLoader: () => storeCompleter.future),
    );
    await tester.pump();

    expect(find.byType(BrandedSplashScreen), findsOneWidget);
    expect(find.text('Menyiapkan data belajar...'), findsOneWidget);
    expect(find.text('RiLearn'), findsOneWidget);

    storeCompleter.complete(StudyStore());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byType(BrandedSplashScreen), findsNothing);
    expect(find.byType(OnboardingPage), findsOneWidget);
  });

  testWidgets('gagal memuat menampilkan error dan tombol coba lagi', (
    tester,
  ) async {
    _setPhoneSize(tester);
    var attempts = 0;
    final store = StudyStore();

    await tester.pumpWidget(
      BootstrapApp(
        storeLoader: () async {
          attempts++;
          if (attempts == 1) throw StateError('rusak');
          return store;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.textContaining('Data belajar gagal dimuat'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byType(OnboardingPage), findsOneWidget);
  });

  testWidgets('bootstrap timeout menampilkan error dan bisa dicoba lagi', (
    tester,
  ) async {
    _setPhoneSize(tester);
    var attempts = 0;
    final store = StudyStore();

    await tester.pumpWidget(
      BootstrapApp(
        bootstrapTimeout: const Duration(milliseconds: 200),
        storeLoader: () {
          attempts++;
          if (attempts == 1) return Completer<StudyStore>().future;
          return Future.value(store);
        },
      ),
    );
    await tester.pump();
    expect(find.byType(BrandedSplashScreen), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.textContaining('terlalu lama'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byType(OnboardingPage), findsOneWidget);
  });
}
