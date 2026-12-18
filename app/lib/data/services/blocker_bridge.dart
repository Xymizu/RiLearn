import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/blocker_models.dart';

class BlockerException implements Exception {
  const BlockerException(this.method, this.code, [this.message]);

  final String method;
  final String code;
  final String? message;

  @override
  String toString() {
    final detail = message;
    if (detail != null && detail.trim().isNotEmpty) return detail;
    return 'Panggilan $method gagal ($code).';
  }
}

abstract interface class BlockerBridge {
  Future<bool> isSupported();
  Future<BlockerStatus> status();
  Future<bool> isAccessibilityEnabled();
  Future<List<InstalledApp>> listLaunchableApps();
  Future<List<BlockedAppConfig>> getBlockedApps();
  Future<void> setBlockedApps(List<BlockedAppConfig> apps);
  Future<void> setEnabled(bool value);
  Future<void> openAccessibilitySettings();
  Future<void> openBatteryOptimizationSettings();
  Future<void> openOverlaySettings();
  Future<void> openAppDetails();
  Future<List<GateProgressDelta>> takePendingDeltas();
}

class MethodChannelBlockerBridge implements BlockerBridge {
  MethodChannelBlockerBridge({
    MethodChannel? channel,
    this.timeout = const Duration(seconds: 6),
    bool? supportedOverride,
  }) : _channel = channel ?? const MethodChannel('rilearn/blocker'),
       _supportedOverride = supportedOverride;

  final MethodChannel _channel;
  final Duration timeout;
  final bool? _supportedOverride;

  bool get _supported =>
      _supportedOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  Future<dynamic> _invoke(String method, [dynamic arguments]) async {
    if (!_supported) return null;
    try {
      return await _channel
          .invokeMethod<dynamic>(method, arguments)
          .timeout(timeout);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      throw BlockerException(method, error.code, error.message);
    } on TimeoutException {
      throw BlockerException(
        method,
        'timeout',
        'Panggilan $method terlalu lama. Coba lagi.',
      );
    }
  }

  @override
  Future<bool> isSupported() async => (await _invoke('isSupported')) == true;

  @override
  Future<BlockerStatus> status() async {
    final raw = await _invoke('getStatus');
    if (raw is Map) return BlockerStatus.fromMap(raw);
    return BlockerStatus.unsupported;
  }

  @override
  Future<bool> isAccessibilityEnabled() async =>
      (await _invoke('isAccessibilityEnabled')) == true;

  @override
  Future<List<InstalledApp>> listLaunchableApps() async {
    final raw = await _invoke('listLaunchableApps');
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) InstalledApp.fromMap(item),
    ];
  }

  @override
  Future<List<BlockedAppConfig>> getBlockedApps() async {
    final raw = await _invoke('getBlockedApps');
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) BlockedAppConfig.fromMap(item),
    ];
  }

  @override
  Future<void> setBlockedApps(List<BlockedAppConfig> apps) async {
    await _invoke('setBlockedApps', [for (final app in apps) app.toMap()]);
  }

  @override
  Future<void> setEnabled(bool value) async {
    await _invoke('setBlockerEnabled', value);
  }

  @override
  Future<void> openAccessibilitySettings() async {
    await _invoke('openAccessibilitySettings');
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    await _invoke('openBatteryOptimizationSettings');
  }

  @override
  Future<void> openOverlaySettings() async {
    await _invoke('openOverlaySettings');
  }

  @override
  Future<void> openAppDetails() async {
    await _invoke('openAppDetails');
  }

  @override
  Future<List<GateProgressDelta>> takePendingDeltas() async {
    final raw = await _invoke('takePendingDeltas');
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) GateProgressDelta.fromMap(item),
    ];
  }
}

abstract interface class GateBridge {
  Future<GateLaunchConfig?> config();
  Future<void> recordDelta(GateProgressDelta delta);
  Future<void> passGate();
  Future<void> giveUp();
}

class MethodChannelGateBridge implements GateBridge {
  MethodChannelGateBridge({
    MethodChannel? channel,
    this.timeout = const Duration(seconds: 6),
    bool? supportedOverride,
  }) : _channel = channel ?? const MethodChannel('rilearn/blocker/gate'),
       _supportedOverride = supportedOverride;

  final MethodChannel _channel;
  final Duration timeout;
  final bool? _supportedOverride;

  bool get _supported =>
      _supportedOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  void setSessionHandler(Future<dynamic> Function(MethodCall call)? handler) {
    _channel.setMethodCallHandler(handler);
  }

  Future<dynamic> _invoke(String method, [dynamic arguments]) async {
    if (!_supported) return null;
    try {
      return await _channel
          .invokeMethod<dynamic>(method, arguments)
          .timeout(timeout);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      throw BlockerException(method, error.code, error.message);
    } on TimeoutException {
      throw BlockerException(
        method,
        'timeout',
        'Panggilan $method terlalu lama. Coba lagi.',
      );
    }
  }

  @override
  Future<GateLaunchConfig?> config() async {
    final raw = await _invoke('getConfig');
    if (raw is Map) return GateLaunchConfig.fromMap(raw);
    return null;
  }

  @override
  Future<void> recordDelta(GateProgressDelta delta) async {
    await _invoke('recordDelta', jsonEncode(delta.toMap()));
  }

  @override
  Future<void> passGate() async {
    await _invoke('passGate');
  }

  @override
  Future<void> giveUp() async {
    await _invoke('giveUp');
  }

  Future<void> notifySessionShown() async {
    await _invoke('gateShown');
  }
}
