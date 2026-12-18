import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/core/widgets/app_loading.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/data/services/blocker_bridge.dart';
import 'package:jpnarabu_app/domain/models/blocker_models.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';
import 'package:jpnarabu_app/gate_main.dart';
import 'package:jpnarabu_app/presentation/pages/gate_page.dart';

const _deck = StudyDeck(
  id: 'gate-deck',
  name: 'Gate Deck',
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
  meaning: 'arti$id',
  example: '',
  order: order,
  deckId: _deck.id,
);

StudyStore _store() {
  final store = StudyStore()..cards = [_card('a', 1), _card('b', 2)];
  store.customDecks.add(_deck);
  return store;
}

GateLaunchConfig _config() => const GateLaunchConfig(
  packageName: 'com.example.app',
  appLabel: 'Contoh',
  deckId: 'gate-deck',
  targetType: GateTargetType.cards,
  targetCards: 2,
  targetMinutes: 1,
  graceMinutes: 10,
);

class _FakeGateBridge implements GateBridge {
  GateLaunchConfig? configValue;
  Object? configError;
  Completer<GateLaunchConfig?>? configCompleter;
  int passCount = 0;
  int giveUpCount = 0;

  @override
  Future<GateLaunchConfig?> config() async {
    final error = configError;
    if (error != null) throw error;
    final completer = configCompleter;
    if (completer != null) return completer.future;
    return configValue;
  }

  @override
  Future<void> giveUp() async => giveUpCount++;

  @override
  Future<void> passGate() async => passCount++;

  @override
  Future<void> recordDelta(GateProgressDelta delta) async {}
}

void _setPhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('menampilkan splash dan error konfigurasi setelah idle', (
    tester,
  ) async {
    _setPhoneSize(tester);
    final storeCompleter = Completer<StudyStore>();
    final bridge = _FakeGateBridge();

    await tester.pumpWidget(
      GateBootstrap(
        bridge: bridge,
        storeLoader: () => storeCompleter.future,
        idleConfigTimeout: const Duration(milliseconds: 30),
      ),
    );
    await tester.pump();

    expect(find.byType(BrandedSplashScreen), findsOneWidget);
    expect(find.text('Menyiapkan gerbang hafalan...'), findsOneWidget);
    expect(find.text('Gerbang Hafalan'), findsOneWidget);

    storeCompleter.complete(_store());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();

    expect(find.byType(BrandedSplashScreen), findsNothing);
    expect(find.text('Gerbang tidak bisa dibuka'), findsOneWidget);
    expect(find.text('Konfigurasi gerbang tidak ditemukan.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Kembali'), findsOneWidget);
  });

  testWidgets('error konfigurasi bisa kembali atau mencoba lagi', (
    tester,
  ) async {
    _setPhoneSize(tester);
    final bridge = _FakeGateBridge()
      ..configError = const BlockerException(
        'getConfig',
        'offline',
        'Layanan gerbang tidak merespons.',
      );

    await tester.pumpWidget(
      GateBootstrap(
        bridge: bridge,
        storeLoader: () async => _store(),
        idleConfigTimeout: const Duration(seconds: 1),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Gerbang tidak bisa dibuka'), findsOneWidget);
    expect(find.text('Layanan gerbang tidak merespons.'), findsOneWidget);

    await tester.tap(find.text('Kembali'));
    await tester.pump();
    expect(bridge.giveUpCount, 1);

    bridge.configError = null;
    bridge.configValue = _config();
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(GatePage), findsOneWidget);
    expect(find.text('Sudah hafal'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('perintah native openGate dan closeGate mengatur sesi', (
    tester,
  ) async {
    _setPhoneSize(tester);
    const channel = MethodChannel('test/gate');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var shownCount = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'gateShown') {
        shownCount++;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(channel, null),
    );
    final bridge = MethodChannelGateBridge(
      channel: channel,
      supportedOverride: true,
      timeout: const Duration(milliseconds: 200),
    );

    await tester.pumpWidget(
      GateBootstrap(
        bridge: bridge,
        storeLoader: () async => _store(),
        idleConfigTimeout: const Duration(seconds: 30),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(BrandedSplashScreen), findsOneWidget);

    Future<Object?> sendNative(MethodCall call) async {
      final reply = Completer<ByteData?>();
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(call),
        reply.complete,
      );
      final data = await reply.future;
      return data == null
          ? null
          : const StandardMethodCodec().decodeEnvelope(data);
    }

    final openResult = await sendNative(
      const MethodCall('openGate', {
        'packageName': 'com.example.app',
        'appLabel': 'Contoh',
        'deckId': 'gate-deck',
        'targetType': 'cards',
        'targetCards': 2,
        'targetMinutes': 1,
        'graceMinutes': 10,
      }),
    );
    expect(openResult, isTrue);
    await tester.pump();
    await tester.pump();

    expect(find.byType(GatePage), findsOneWidget);
    expect(find.text('Sudah hafal'), findsOneWidget);
    expect(shownCount, 1);

    final closeResult = await sendNative(const MethodCall('closeGate'));
    expect(closeResult, isTrue);
    await tester.pump();

    expect(find.byType(GatePage), findsNothing);
    expect(find.byType(BrandedSplashScreen), findsOneWidget);
  });
}
