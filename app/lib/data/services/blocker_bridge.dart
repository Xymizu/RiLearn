import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/blocker_models.dart';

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
  MethodChannelBlockerBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('rilearn/blocker');

  final MethodChannel _channel;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<dynamic> _invoke(String method, [dynamic arguments]) async {
    if (!_supported) return null;
    try {
      return await _channel.invokeMethod<dynamic>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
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
  MethodChannelGateBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('rilearn/blocker/gate');

  final MethodChannel _channel;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<GateLaunchConfig?> config() async {
    if (!_supported) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('getConfig');
      if (raw is Map) return GateLaunchConfig.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
    return null;
  }

  @override
  Future<void> recordDelta(GateProgressDelta delta) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<dynamic>(
        'recordDelta',
        jsonEncode(delta.toMap()),
      );
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<void> passGate() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<dynamic>('passGate');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<void> giveUp() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<dynamic>('giveUp');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
