import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/data/services/blocker_bridge.dart';
import 'package:jpnarabu_app/domain/models/blocker_models.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('test/blocker'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('test/blocker-timeout'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('test/gate'),
      null,
    );
  });

  test('membaca status, aplikasi, dan delta dari channel blocker', () async {
    const channel = MethodChannel('test/blocker');
    List<dynamic>? savedApps;
    dynamic enabledValue;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isSupported':
          return true;
        case 'getStatus':
          return {
            'supported': true,
            'blockerEnabled': true,
            'accessibilityEnabled': true,
            'batteryOptimized': false,
            'pendingDeltaCount': 2,
            'overlayGranted': true,
          };
        case 'getBlockedApps':
          return [
            {
              'packageName': 'com.tiktok',
              'appLabel': 'TikTok',
              'deckId': 'kotoba-n5',
              'targetType': 'minutes',
              'targetCards': 10,
              'targetMinutes': 15,
              'graceMinutes': 5,
              'enabled': true,
            },
          ];
        case 'listLaunchableApps':
          return [
            {'packageName': 'com.tiktok', 'appLabel': 'TikTok'},
          ];
        case 'takePendingDeltas':
          return [
            {
              'id': 'delta-1',
              'cardId': 'kotoba-n5-0001',
              'deckId': 'kotoba-n5',
              'mode': 'manual',
              'memorized': true,
              'reviewedAt': '2026-01-02T03:04:05.000Z',
            },
          ];
        case 'setBlockedApps':
          savedApps = call.arguments as List<dynamic>;
          return null;
        case 'setBlockerEnabled':
          enabledValue = call.arguments;
          return null;
        default:
          return null;
      }
    });
    final bridge = MethodChannelBlockerBridge(
      channel: channel,
      supportedOverride: true,
      timeout: const Duration(milliseconds: 100),
    );

    expect(await bridge.isSupported(), isTrue);
    final status = await bridge.status();
    expect(status.supported, isTrue);
    expect(status.blockerEnabled, isTrue);
    expect(status.accessibilityEnabled, isTrue);
    expect(status.overlayGranted, isTrue);
    expect(status.pendingDeltaCount, 2);

    final apps = await bridge.getBlockedApps();
    expect(apps, hasLength(1));
    expect(apps.single.packageName, 'com.tiktok');
    expect(apps.single.targetType, GateTargetType.minutes);
    expect(apps.single.targetMinutes, 15);
    expect(apps.single.graceMinutes, 5);

    final launchable = await bridge.listLaunchableApps();
    expect(launchable.single.appLabel, 'TikTok');

    final deltas = await bridge.takePendingDeltas();
    expect(deltas.single.cardId, 'kotoba-n5-0001');
    expect(deltas.single.memorized, isTrue);
    expect(deltas.single.reviewedAt.isUtc, isTrue);

    await bridge.setBlockedApps(apps);
    expect(savedApps, hasLength(1));
    expect((savedApps!.single as Map)['packageName'], 'com.tiktok');
    expect((savedApps!.single as Map)['targetType'], 'minutes');

    await bridge.setEnabled(false);
    expect(enabledValue, isFalse);
  });

  test('PlatformException diterjemahkan menjadi BlockerException', () async {
    const channel = MethodChannel('test/blocker');
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'akses_ditolak',
        message: 'Izin gerbang ditolak.',
      );
    });
    final bridge = MethodChannelBlockerBridge(
      channel: channel,
      supportedOverride: true,
      timeout: const Duration(milliseconds: 100),
    );

    await expectLater(
      bridge.setEnabled(true),
      throwsA(
        isA<BlockerException>()
            .having((error) => error.method, 'method', 'setBlockerEnabled')
            .having((error) => error.code, 'code', 'akses_ditolak')
            .having(
              (error) => error.toString(),
              'message',
              'Izin gerbang ditolak.',
            ),
      ),
    );
  });

  test('panggilan yang tidak selesai menghasilkan BlockerException timeout', () async {
    const channel = MethodChannel('test/blocker-timeout');
    final pending = Completer<dynamic>();
    messenger.setMockMethodCallHandler(channel, (call) => pending.future);
    final bridge = MethodChannelBlockerBridge(
      channel: channel,
      supportedOverride: true,
      timeout: const Duration(milliseconds: 20),
    );

    await expectLater(
      bridge.status(),
      throwsA(
        isA<BlockerException>()
            .having((error) => error.method, 'method', 'getStatus')
            .having((error) => error.code, 'code', 'timeout')
            .having(
              (error) => error.toString(),
              'message',
              contains('terlalu lama'),
            ),
      ),
    );
    pending.complete(null);
  });

  test('MissingPluginException dan platform tidak didukung aman', () async {
    const missing = MethodChannel('test/blocker-missing');
    final missingBridge = MethodChannelBlockerBridge(
      channel: missing,
      supportedOverride: true,
      timeout: const Duration(milliseconds: 100),
    );
    final status = await missingBridge.status();
    expect(status.supported, isFalse);
    await missingBridge.setEnabled(true);
    expect(await missingBridge.getBlockedApps(), isEmpty);

    const channel = MethodChannel('test/blocker');
    var called = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      called++;
      return true;
    });
    final unsupported = MethodChannelBlockerBridge(
      channel: channel,
      supportedOverride: false,
    );
    expect(await unsupported.isSupported(), isFalse);
    expect((await unsupported.status()).supported, isFalse);
    expect(called, 0);
  });

  test('GateBridge meneruskan config, delta, passGate, giveUp, dan gateShown', () async {
    const channel = MethodChannel('test/gate');
    final methods = <String>[];
    Map<String, dynamic>? recordedDelta;
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      if (call.method == 'getConfig') {
        return {
          'packageName': 'com.tiktok',
          'appLabel': 'TikTok',
          'deckId': 'kotoba-n5',
          'targetType': 'cards',
          'targetCards': 5,
          'targetMinutes': 3,
          'graceMinutes': 7,
        };
      }
      if (call.method == 'recordDelta') {
        recordedDelta =
            jsonDecode(call.arguments as String) as Map<String, dynamic>;
      }
      return null;
    });
    final bridge = MethodChannelGateBridge(
      channel: channel,
      supportedOverride: true,
      timeout: const Duration(milliseconds: 100),
    );

    final config = await bridge.config();
    expect(config, isNotNull);
    expect(config!.packageName, 'com.tiktok');
    expect(config.targetCards, 5);
    expect(config.graceMinutes, 7);

    final delta = GateProgressDelta(
      id: 'delta-1',
      cardId: 'kotoba-n5-0001',
      deckId: 'kotoba-n5',
      mode: SchedulerMode.manual,
      reviewedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      memorized: true,
    );
    await bridge.recordDelta(delta);
    expect(recordedDelta?['cardId'], 'kotoba-n5-0001');
    expect(recordedDelta?['mode'], 'manual');
    expect(recordedDelta?['memorized'], true);
    expect(recordedDelta?['reviewedAt'], '2026-01-02T03:04:05.000Z');
    expect(recordedDelta?.containsKey('rating'), isFalse);

    await bridge.passGate();
    await bridge.giveUp();
    await bridge.notifySessionShown();

    expect(methods, [
      'getConfig',
      'recordDelta',
      'passGate',
      'giveUp',
      'gateShown',
    ]);
  });

  test('sesi native openGate/closeGate diteruskan ke handler Dart', () async {
    const channel = MethodChannel('test/gate');
    final bridge = MethodChannelGateBridge(
      channel: channel,
      supportedOverride: true,
    );
    final received = <MethodCall>[];
    bridge.setSessionHandler((call) async {
      received.add(call);
      return true;
    });
    addTearDown(() => bridge.setSessionHandler(null));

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
        'packageName': 'com.tiktok',
        'appLabel': 'TikTok',
        'deckId': 'kotoba-n5',
      }),
    );
    expect(openResult, isTrue);
    expect(received.single.method, 'openGate');
    expect((received.single.arguments as Map)['packageName'], 'com.tiktok');

    final closeResult = await sendNative(const MethodCall('closeGate'));
    expect(closeResult, isTrue);
    expect(received.last.method, 'closeGate');
  });
}
