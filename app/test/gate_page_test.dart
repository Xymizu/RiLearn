import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:jpnarabu_app/core/theme/app_theme.dart' as theme;
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/data/services/blocker_bridge.dart';
import 'package:jpnarabu_app/domain/models/blocker_models.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';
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

class _FakeGateBridge implements GateBridge {
  int passCount = 0;
  int giveUpCount = 0;
  final List<GateProgressDelta> deltas = [];

  @override
  Future<GateLaunchConfig?> config() async => null;

  @override
  Future<void> giveUp() async => giveUpCount++;

  @override
  Future<void> passGate() async => passCount++;

  @override
  Future<void> recordDelta(GateProgressDelta delta) async => deltas.add(delta);
}

GateLaunchConfig _config({
  GateTargetType targetType = GateTargetType.cards,
  int targetCards = 2,
  int targetMinutes = 1,
}) => GateLaunchConfig(
  packageName: 'com.example.app',
  appLabel: 'Contoh',
  deckId: _deck.id,
  targetType: targetType,
  targetCards: targetCards,
  targetMinutes: targetMinutes,
  graceMinutes: 10,
);

StudyStore _store() {
  final store = StudyStore()..cards = [_card('a', 1), _card('b', 2)];
  store.customDecks.add(_deck);
  return store;
}

void main() {
  testWidgets('gerbang mode manual lulus setelah target kartu tercapai', (
    tester,
  ) async {
    final store = _store();
    final bridge = _FakeGateBridge();
    await tester.pumpWidget(
      ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: MaterialApp(
          theme: theme.AppTheme.light(),
          home: GatePage(config: _config(), bridge: bridge),
        ),
      ),
    );

    expect(find.text('Sudah hafal'), findsOneWidget);
    expect(find.text('0 / 2 kartu'), findsNothing);
    expect(find.textContaining('0 / 2 kartu'), findsOneWidget);

    await tester.tap(find.text('Sudah hafal'));
    await tester.pumpAndSettle();

    expect(bridge.passCount, 0);

    await tester.tap(find.text('Sudah hafal'));
    await tester.pumpAndSettle();

    expect(bridge.passCount, 1);
    expect(bridge.deltas, hasLength(2));
    expect(
      bridge.deltas.every((delta) => delta.mode == SchedulerMode.manual),
      isTrue,
    );
    expect(bridge.deltas.every((delta) => delta.memorized == true), isTrue);
    expect(store.history, isEmpty);
    expect(find.textContaining('Hafalan selesai'), findsOneWidget);
  });

  testWidgets('gerbang mode FSRS memakai rating dan mencatat delta', (
    tester,
  ) async {
    final store = _store();
    store.settings.deckSchedulers[_deck.id] = SchedulerMode.fsrs;
    final bridge = _FakeGateBridge();
    await tester.pumpWidget(
      ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: MaterialApp(
          theme: theme.AppTheme.light(),
          home: GatePage(config: _config(targetCards: 1), bridge: bridge),
        ),
      ),
    );

    expect(find.text('Bagus'), findsOneWidget);
    await tester.tap(find.text('Bagus'));
    await tester.pumpAndSettle();

    expect(bridge.passCount, 1);
    expect(bridge.deltas, hasLength(1));
    expect(bridge.deltas.single.mode, SchedulerMode.fsrs);
    expect(bridge.deltas.single.rating, 'good');
    expect(store.progressFor(bridge.deltas.single.cardId).fsrsState, isNotNull);
  });

  testWidgets('gerbang target durasi lulus setelah waktu dan satu review', (
    tester,
  ) async {
    var now = DateTime(2026, 1, 1, 10);
    final store = _store();
    final bridge = _FakeGateBridge();
    await tester.pumpWidget(
      ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: MaterialApp(
          theme: theme.AppTheme.light(),
          home: GatePage(
            config: _config(
              targetType: GateTargetType.minutes,
              targetMinutes: 1,
            ),
            bridge: bridge,
            clock: () => now,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Sudah hafal'));
    await tester.pump();
    expect(bridge.passCount, 0);

    now = now.add(const Duration(minutes: 1, seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(bridge.passCount, 1);
    expect(find.textContaining('Hafalan selesai'), findsOneWidget);
  });
}
