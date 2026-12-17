import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/domain/models/blocker_models.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';

void main() {
  test('BlockedAppConfig round-trip mempertahankan semua field', () {
    const config = BlockedAppConfig(
      packageName: 'com.zhiliaoapp.musically',
      appLabel: 'TikTok',
      deckId: 'kotoba-n5',
      targetType: GateTargetType.minutes,
      targetCards: 12,
      targetMinutes: 7,
      graceMinutes: 15,
      enabled: false,
    );

    final restored = BlockedAppConfig.fromMap(config.toMap());

    expect(restored.packageName, config.packageName);
    expect(restored.appLabel, config.appLabel);
    expect(restored.deckId, config.deckId);
    expect(restored.targetType, GateTargetType.minutes);
    expect(restored.targetCards, 12);
    expect(restored.targetMinutes, 7);
    expect(restored.graceMinutes, 15);
    expect(restored.enabled, isFalse);
  });

  test('BlockedAppConfig memberi default aman untuk data lama', () {
    final restored = BlockedAppConfig.fromMap({
      'packageName': 'com.example.app',
      'appLabel': 'Contoh',
      'deckId': 'kanji-n5',
    });

    expect(restored.targetType, GateTargetType.cards);
    expect(restored.targetCards, 10);
    expect(restored.targetMinutes, 5);
    expect(restored.graceMinutes, 10);
    expect(restored.enabled, isTrue);
    expect(restored.targetLabel, '10 kartu');
  });

  test('GateProgressDelta round-trip menyimpan rating dan waktu UTC', () {
    final delta = GateProgressDelta(
      id: 'delta-1',
      cardId: 'card-1',
      deckId: 'kotoba-n5',
      mode: SchedulerMode.fsrs,
      rating: 'good',
      reviewedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
    );

    final restored = GateProgressDelta.fromMap(delta.toMap());

    expect(restored.id, 'delta-1');
    expect(restored.cardId, 'card-1');
    expect(restored.deckId, 'kotoba-n5');
    expect(restored.mode, SchedulerMode.fsrs);
    expect(restored.rating, 'good');
    expect(restored.reviewedAt.isUtc, isTrue);
    expect(restored.reviewedAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
  });

  test('GateLaunchConfig membaca konfigurasi native', () {
    final config = GateLaunchConfig.fromMap({
      'packageName': 'com.example.app',
      'appLabel': 'Contoh',
      'deckId': 'kanji-n5',
      'targetType': 'minutes',
      'targetCards': 10,
      'targetMinutes': 3,
      'graceMinutes': 5,
    });

    expect(config.targetType, GateTargetType.minutes);
    expect(config.targetMinutes, 3);
    expect(config.graceMinutes, 5);
  });

  test('BlockerStatus unsupported dipakai saat platform tidak mendukung', () {
    expect(BlockerStatus.unsupported.supported, isFalse);
    expect(BlockerStatus.unsupported.blockerEnabled, isFalse);
    expect(BlockerStatus.unsupported.overlayGranted, isFalse);
  });

  test('BlockerStatus membaca status overlay', () {
    final status = BlockerStatus.fromMap({
      'supported': true,
      'blockerEnabled': true,
      'accessibilityEnabled': true,
      'batteryOptimized': false,
      'pendingDeltaCount': 2,
      'overlayGranted': true,
    });

    expect(status.overlayGranted, isTrue);
    expect(status.pendingDeltaCount, 2);
  });
}
