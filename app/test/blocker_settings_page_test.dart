import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:jpnarabu_app/core/theme/app_theme.dart';
import 'package:jpnarabu_app/core/widgets/app_loading.dart';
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
  Object? statusError;
  Object? appsError;
  Object? setBlockedAppsError;
  Object? setEnabledError;
  Object? launchableAppsError;
  Completer<BlockerStatus>? statusCompleter;
  Completer<List<BlockedAppConfig>>? appsCompleter;

  List<BlockedAppConfig> get apps => List.unmodifiable(_apps);

  @override
  Future<BlockerStatus> status() async {
    final error = statusError;
    if (error != null) throw error;
    final completer = statusCompleter;
    if (completer != null) return completer.future;
    return _status;
  }

  @override
  Future<bool> isSupported() async => _status.supported;

  @override
  Future<bool> isAccessibilityEnabled() async => _status.accessibilityEnabled;

  @override
  Future<List<InstalledApp>> listLaunchableApps() async {
    final error = launchableAppsError;
    if (error != null) throw error;
    return const [InstalledApp(packageName: 'com.tiktok', appLabel: 'TikTok')];
  }

  @override
  Future<List<BlockedAppConfig>> getBlockedApps() async {
    final error = appsError;
    if (error != null) throw error;
    final completer = appsCompleter;
    if (completer != null) return completer.future;
    return List.of(_apps);
  }

  @override
  Future<void> setBlockedApps(List<BlockedAppConfig> apps) async {
    final error = setBlockedAppsError;
    if (error != null) throw error;
    _apps = List.of(apps);
    savedCount++;
  }

  @override
  Future<void> setEnabled(bool value) async {
    final error = setEnabledError;
    if (error != null) throw error;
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

  testWidgets('menampilkan skeleton lalu konten setelah data dimuat', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge();
    final statusCompleter = Completer<BlockerStatus>();
    final appsCompleter = Completer<List<BlockedAppConfig>>();
    bridge.statusCompleter = statusCompleter;
    bridge.appsCompleter = appsCompleter;

    await _pump(tester, bridge: bridge);
    expect(find.byType(SkeletonBox), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    statusCompleter.complete(
      const BlockerStatus(
        supported: true,
        blockerEnabled: true,
        accessibilityEnabled: true,
        batteryOptimized: false,
        pendingDeltaCount: 0,
      ),
    );
    appsCompleter.complete(const []);
    await tester.pumpAndSettle();

    expect(find.byType(SkeletonBox), findsNothing);
    expect(find.text('Layanan aksesibilitas'), findsOneWidget);
    expect(find.text('Tambah aplikasi'), findsOneWidget);
  });

  testWidgets('gagal memuat menampilkan error dan bisa mencoba lagi', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge()
      ..statusError = const BlockerException(
        'getStatus',
        'offline',
        'Layanan gerbang sedang sibuk.',
      );
    await _pump(tester, bridge: bridge);

    expect(find.text('Gagal memuat gerbang'), findsOneWidget);
    expect(find.text('Layanan gerbang sedang sibuk.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    bridge.statusError = null;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat gerbang'), findsNothing);
    expect(find.text('Layanan aksesibilitas'), findsOneWidget);
  });

  testWidgets('gagal mengubah master switch mengembalikan status semula', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge()
      ..setEnabledError = const BlockerException(
        'setBlockerEnabled',
        'gagal',
        'Tidak bisa mengubah gerbang.',
      );
    await _pump(tester, bridge: bridge);

    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    expect(bridge.lastEnabled, isNull);
    expect(find.textContaining('Gagal mengubah status gerbang'), findsOneWidget);
  });

  testWidgets('gagal menyimpan perubahan aplikasi dikembalikan semula', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge(
      apps: const [
        BlockedAppConfig(
          packageName: 'com.tiktok',
          appLabel: 'TikTok',
          deckId: 'kotoba-n5',
        ),
      ],
    )..setBlockedAppsError = const BlockerException(
      'setBlockedApps',
      'gagal',
      'Penyimpanan tidak tersedia.',
    );
    await _pump(tester, bridge: bridge);

    expect(find.byType(Switch), findsNWidgets(2));
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();

    expect(bridge.apps.single.enabled, isTrue);
    expect(bridge.savedCount, 0);
    expect(tester.widget<Switch>(find.byType(Switch).at(1)).value, isTrue);
    expect(find.textContaining('Gagal menyimpan perubahan'), findsOneWidget);
  });

  testWidgets('master switch tanpa izin aksesibilitas menampilkan panduan', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge(
      status: const BlockerStatus(
        supported: true,
        blockerEnabled: false,
        accessibilityEnabled: false,
        batteryOptimized: false,
        pendingDeltaCount: 0,
      ),
    );
    await _pump(tester, bridge: bridge);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(find.text('Izin aksesibilitas belum aktif'), findsOneWidget);
    expect(bridge.lastEnabled, isNull);
    expect(bridge.accessibilityOpened, 0);

    await tester.tap(find.text('Buka setelan'));
    await tester.pumpAndSettle();

    expect(bridge.accessibilityOpened, 1);
    expect(bridge.lastEnabled, isNull);
  });

  testWidgets('picker aplikasi menampilkan error dan bisa mencoba lagi', (
    tester,
  ) async {
    final bridge = _FakeBlockerBridge()
      ..launchableAppsError = const BlockerException(
        'listLaunchableApps',
        'gagal',
        'Daftar aplikasi gagal dibaca.',
      );
    await _pump(tester, bridge: bridge);

    await tester.tap(find.text('Tambah aplikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat aplikasi'), findsOneWidget);
    expect(find.text('Daftar aplikasi gagal dibaca.'), findsOneWidget);

    bridge.launchableAppsError = null;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat aplikasi'), findsNothing);
    expect(find.text('TikTok'), findsOneWidget);
  });
}
