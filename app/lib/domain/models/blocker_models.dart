import 'card_models.dart';

enum GateTargetType { cards, minutes }

GateTargetType _parseGateTargetType(Object? value) {
  for (final type in GateTargetType.values) {
    if (type.name == value) return type;
  }
  return GateTargetType.cards;
}

class BlockedAppConfig {
  const BlockedAppConfig({
    required this.packageName,
    required this.appLabel,
    required this.deckId,
    this.targetType = GateTargetType.cards,
    this.targetCards = 10,
    this.targetMinutes = 5,
    this.graceMinutes = 10,
    this.enabled = true,
  });

  final String packageName;
  final String appLabel;
  final String deckId;
  final GateTargetType targetType;
  final int targetCards;
  final int targetMinutes;
  final int graceMinutes;
  final bool enabled;

  String get targetLabel => switch (targetType) {
    GateTargetType.cards => '$targetCards kartu',
    GateTargetType.minutes => '$targetMinutes menit',
  };

  BlockedAppConfig copyWith({
    String? packageName,
    String? appLabel,
    String? deckId,
    GateTargetType? targetType,
    int? targetCards,
    int? targetMinutes,
    int? graceMinutes,
    bool? enabled,
  }) => BlockedAppConfig(
    packageName: packageName ?? this.packageName,
    appLabel: appLabel ?? this.appLabel,
    deckId: deckId ?? this.deckId,
    targetType: targetType ?? this.targetType,
    targetCards: targetCards ?? this.targetCards,
    targetMinutes: targetMinutes ?? this.targetMinutes,
    graceMinutes: graceMinutes ?? this.graceMinutes,
    enabled: enabled ?? this.enabled,
  );

  Map<String, dynamic> toMap() => {
    'packageName': packageName,
    'appLabel': appLabel,
    'deckId': deckId,
    'targetType': targetType.name,
    'targetCards': targetCards,
    'targetMinutes': targetMinutes,
    'graceMinutes': graceMinutes,
    'enabled': enabled,
  };

  factory BlockedAppConfig.fromMap(Map<dynamic, dynamic> map) =>
      BlockedAppConfig(
        packageName: map['packageName'] as String? ?? '',
        appLabel: map['appLabel'] as String? ?? '',
        deckId: map['deckId'] as String? ?? '',
        targetType: _parseGateTargetType(map['targetType']),
        targetCards: (map['targetCards'] as num?)?.toInt() ?? 10,
        targetMinutes: (map['targetMinutes'] as num?)?.toInt() ?? 5,
        graceMinutes: (map['graceMinutes'] as num?)?.toInt() ?? 10,
        enabled: map['enabled'] as bool? ?? true,
      );
}

class InstalledApp {
  const InstalledApp({required this.packageName, required this.appLabel});

  final String packageName;
  final String appLabel;

  factory InstalledApp.fromMap(Map<dynamic, dynamic> map) => InstalledApp(
    packageName: map['packageName'] as String? ?? '',
    appLabel: map['appLabel'] as String? ?? '',
  );
}

class BlockerStatus {
  const BlockerStatus({
    required this.supported,
    required this.blockerEnabled,
    required this.accessibilityEnabled,
    required this.batteryOptimized,
    required this.pendingDeltaCount,
    this.overlayGranted = false,
  });

  final bool supported;
  final bool blockerEnabled;
  final bool accessibilityEnabled;
  final bool batteryOptimized;
  final int pendingDeltaCount;
  final bool overlayGranted;

  static const unsupported = BlockerStatus(
    supported: false,
    blockerEnabled: false,
    accessibilityEnabled: false,
    batteryOptimized: false,
    pendingDeltaCount: 0,
  );

  factory BlockerStatus.fromMap(Map<dynamic, dynamic> map) => BlockerStatus(
    supported: map['supported'] as bool? ?? false,
    blockerEnabled: map['blockerEnabled'] as bool? ?? false,
    accessibilityEnabled: map['accessibilityEnabled'] as bool? ?? false,
    batteryOptimized: map['batteryOptimized'] as bool? ?? false,
    pendingDeltaCount: (map['pendingDeltaCount'] as num?)?.toInt() ?? 0,
    overlayGranted: map['overlayGranted'] as bool? ?? false,
  );
}

class GateLaunchConfig {
  const GateLaunchConfig({
    required this.packageName,
    required this.appLabel,
    required this.deckId,
    required this.targetType,
    required this.targetCards,
    required this.targetMinutes,
    required this.graceMinutes,
  });

  final String packageName;
  final String appLabel;
  final String deckId;
  final GateTargetType targetType;
  final int targetCards;
  final int targetMinutes;
  final int graceMinutes;

  factory GateLaunchConfig.fromMap(Map<dynamic, dynamic> map) =>
      GateLaunchConfig(
        packageName: map['packageName'] as String? ?? '',
        appLabel: map['appLabel'] as String? ?? '',
        deckId: map['deckId'] as String? ?? '',
        targetType: _parseGateTargetType(map['targetType']),
        targetCards: (map['targetCards'] as num?)?.toInt() ?? 10,
        targetMinutes: (map['targetMinutes'] as num?)?.toInt() ?? 5,
        graceMinutes: (map['graceMinutes'] as num?)?.toInt() ?? 10,
      );
}

class GateProgressDelta {
  const GateProgressDelta({
    required this.id,
    required this.cardId,
    required this.deckId,
    required this.mode,
    required this.reviewedAt,
    this.rating,
    this.memorized,
    this.difficult,
  });

  final String id;
  final String cardId;
  final String deckId;
  final SchedulerMode mode;
  final String? rating;
  final bool? memorized;
  final bool? difficult;
  final DateTime reviewedAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'cardId': cardId,
    'deckId': deckId,
    'mode': mode.name,
    if (rating != null) 'rating': rating,
    if (memorized != null) 'memorized': memorized,
    if (difficult != null) 'difficult': difficult,
    'reviewedAt': reviewedAt.toUtc().toIso8601String(),
  };

  factory GateProgressDelta.fromMap(Map<dynamic, dynamic> map) {
    final mode = SchedulerMode.values.firstWhere(
      (value) => value.name == map['mode'],
      orElse: () => SchedulerMode.manual,
    );
    final rawDate = map['reviewedAt'] as String?;
    return GateProgressDelta(
      id: map['id'] as String? ?? '',
      cardId: map['cardId'] as String? ?? '',
      deckId: map['deckId'] as String? ?? '',
      mode: mode,
      rating: map['rating'] as String?,
      memorized: map['memorized'] as bool?,
      difficult: map['difficult'] as bool?,
      reviewedAt: rawDate == null
          ? DateTime.now().toUtc()
          : DateTime.parse(rawDate).toUtc(),
    );
  }
}
