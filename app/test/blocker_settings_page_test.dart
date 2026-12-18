import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:jpnarabu_app/core/theme/app_theme.dart';
import 'package:jpnarabu_app/data/repositories/study_store.dart';
import 'package:jpnarabu_app/data/services/blocker_bridge.dart';
import 'package:jpnarabu_app/domain/models/blocker_models.dart';
import 'package:jpnarabu_app/presentation/pages/blocker_settings_page.dart';

class _FakeBlockerBridge implements BlockerBridge {
  _FakeBlockerBridge({
    BlockerStatus status = const BlockerStatus(
      supported: true,
      blockerEnabled: true,
      accessibilityEnabled: true,
      batteryOptimized: false,
      pendingDeltaCount: 0,
    ),
    List<BlockedAppConfig> apps = const [],
  }) : _status = status,
       _apps = List.of(apps);

  BlockerStatus _status;
  List<BlockedAppConfig> _apps;
  int savedCount = 0;
  int accessibilityOpened = 0;
  int batteryOpened = 0;
  int overlayOpened = 0;
  int appDetailsOpened = 0;
  bool? lastEnabled;

  List<BlockedAppConfig> get apps => List.unmodifiable(_apps);

  @override
  Future<BlockerStatus> status() async => _status;

  @override
  Future<bool> isSupported() async => _status.supported;

  @override
  Future<bool> isAccessibilityEnabled() async => _status.accessibilityEnabled;

  @override
  Future<List<InstalledApp>> listLaunchableApps() async => const [
    InstalledApp(packageName: 'com.tiktok', appLabel: 'TikTok'),
  ];

  @override
  Future<List<BlockedAppConfig>> getBlockedApps() async => List.of(_apps);

  @override
  Future<void> setBlockedApps(List<BlockedAppConfig> apps) async {
    _apps = List.of(apps);
    savedCount++;
  }

  @override
  Future<void> setEnabled(bool value) async {
    lastEnabled = value;
    _status = BlockerStatus(
      supported: _status.supported,
      blockerEnabled: value,
      accessibilityEnabled: _status.accessibilityEnabled,
      batteryOptimized: _status.batteryOptimized,
      pendingDeltaCount: _status.pendingDeltaCount,
      overlayGranted: _status.overlayGranted,
    );
  }

  @override
  Future<void> openAccessibilitySettings() async => accessibilityOpened++;

  @override
  Future<void> openBatteryOptimizationSettings() async => batteryOpened++;

  @override
  Future<void> openOverlaySettings() async => overlayOpened++;

  @override
  Future<void> openAppDetails() async => appDetailsOpened++;

  @override
  Future<List<GateProgressDelta>> takePendingDeltas() async => const [];
}

Future<void> _pump(
  WidgetTester tester, {
  required _FakeBlockerBridge bridge,
}) async {
  tester.view.physicalSize = const Size(1000, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider<StudyStore>.value(
      value: StudyStore(),
      child: Provider<BlockerBridge>.value(
        value: bridge,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const BlockerSettingsPage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('menampilkan status izin dan membuka setelan', (tester) async {
    final bridge = _FakeBlockerBridge();
    await _pump(tester, bridge: bridge);

    expect(find.text('Gerbang Hafalan'), findsOneWidget);
    expect(find.text('Layanan aksesibilitas'), findsOneWidget);
    expect(find.text('Aktifkan gerbang hafalan'), findsOneWidget);

    final accessibilityTile = find.widgetWithText(
      ListTile,
      'Layanan aksesibilitas',
    );
    await tester.tap(
      find.descendant(of: accessibilityTile, matching: find.text('Buka')),
    );
    await tester.pump();
    expect(bridge.accessibilityOpened, 1);

    final overlayTile = find.widgetWithText(
      ListTile,
      'Tampil di atas aplikasi lain',
    );
    await tester.tap(
      find.descendant(of: overlayTile, matching: find.text('Buka')),
    );
    await tester.pump();
    expect(bridge.overlayOpened, 1);

    await tester.tap(find.text('Atur'));
    await tester.pump();
    expect(bridge.batteryOpened, 1);
  });

  testWidgets('mengubah master switch memanggil bridge', (tester) async {
    final bridge = _FakeBlockerBridge();
    await _pump(tester, bridge: bridge);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(bridge.lastEnabled, isFalse);
  });

  testWidgets('menambah aplikasi lewat picker dan editor', (tester) async {
    final bridge = _FakeBlockerBridge();
    await _pump(tester, bridge: bridge);

    await tester.tap(find.text('Tambah aplikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih aplikasi'), findsOneWidget);

    await tester.tap(find.text('TikTok'));
    await tester.pumpAndSettle();
    expect(find.text('Deck hafalan'), findsOneWidget);

    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(bridge.savedCount, 1);
    expect(bridge.apps, hasLength(1));
    expect(bridge.apps.single.packageName, 'com.tiktok');
    expect(bridge.apps.single.deckId, 'kotoba-n5');
  });

  testWidgets('menambah aplikasi otomatis mengaktifkan master switch', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge(
      status: const BlockerStatus(
        supported: true,
        blockerEnabled: false,
        accessibilityEnabled: true,
        batteryOptimized: false,
        pendingDeltaCount: 0,
      ),
    );
    await _pump(tester, bridge: bridge);

    expect(find.text('Gerbang belum aktif'), findsOneWidget);

    await tester.tap(find.text('Tambah aplikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TikTok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(bridge.lastEnabled, isTrue);
    expect(find.text('Gerbang belum aktif'), findsNothing);
  });

  testWidgets('menghapus aplikasi terjaga', (tester) async {
    final bridge = _FakeBlockerBridge(
      apps: const [
        BlockedAppConfig(
          packageName: 'com.tiktok',
          appLabel: 'TikTok',
          deckId: 'kotoba-n5',
        ),
      ],
    );
    await _pump(tester, bridge: bridge);

    await tester.tap(find.text('TikTok').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(bridge.savedCount, 1);
    expect(bridge.apps, isEmpty);
  });

  testWidgets('platform tidak didukung menampilkan pemberitahuan', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge(status: BlockerStatus.unsupported);
    await _pump(tester, bridge: bridge);

    expect(find.textContaining('hanya tersedia di Android'), findsOneWidget);
    expect(find.text('Tambah aplikasi'), findsNothing);
  });
}
