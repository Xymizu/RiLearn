import 'dart:convert';

enum CardCategory { kanji, kotoba }

enum CardLevel { n5, n4, n3 }

enum CardFilter { all, unseen, memorized, difficult }

enum AppTheme { light, dark }

enum FlashcardTextSize { kecil, sedang, besar }

enum SchedulerMode { manual, fsrs }

class StudyDeck {
  const StudyDeck({
    required this.id,
    required this.name,
    required this.category,
    required this.level,
    required this.isBuiltIn,
  });

  final String id;
  final String name;
  final CardCategory category;
  final CardLevel level;
  final bool isBuiltIn;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'level': level.name,
    'isBuiltIn': isBuiltIn,
  };

  factory StudyDeck.fromJson(Map<String, dynamic> json) => StudyDeck(
    id: json['id'] as String,
    name: json['name'] as String,
    category: CardCategory.values.byName(json['category'] as String),
    level: CardLevel.values.byName(json['level'] as String),
    isBuiltIn: json['isBuiltIn'] as bool? ?? false,
  );
}

class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.name,
    this.description = '',
    this.colorHex,
    this.deckIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final String? colorHex;
  final List<String> deckIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  StudyGroup copyWith({
    String? id,
    String? name,
    String? description,
    String? colorHex,
    List<String>? deckIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StudyGroup(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    colorHex: colorHex ?? this.colorHex,
    deckIds: deckIds ?? this.deckIds,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'colorHex': colorHex,
    'deckIds': deckIds,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory StudyGroup.fromJson(Map<String, dynamic> json) => StudyGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String? ?? '',
    colorHex: json['colorHex'] as String?,
    deckIds: _stringList(json['deckIds']),
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: json['updatedAt'] == null
        ? DateTime.parse(json['createdAt'] as String)
        : DateTime.parse(json['updatedAt'] as String),
  );
}

class StudyCard {
  const StudyCard({
    required this.id,
    required this.category,
    required this.level,
    required this.front,
    required this.reading,
    required this.romaji,
    required this.meaning,
    required this.example,
    required this.order,
    this.deckId = '',
  });

  final String id;
  final CardCategory category;
  final CardLevel level;
  final String front;
  final String reading;
  final String romaji;
  final String meaning;
  final String example;
  final int order;
  final String deckId;

  String get resolvedDeckId =>
      deckId.isNotEmpty ? deckId : '${category.name}-${level.name}';

  StudyCard copyWith({
    String? id,
    CardCategory? category,
    CardLevel? level,
    String? front,
    String? reading,
    String? romaji,
    String? meaning,
    String? example,
    int? order,
    String? deckId,
  }) => StudyCard(
    id: id ?? this.id,
    category: category ?? this.category,
    level: level ?? this.level,
    front: front ?? this.front,
    reading: reading ?? this.reading,
    romaji: romaji ?? this.romaji,
    meaning: meaning ?? this.meaning,
    example: example ?? this.example,
    order: order ?? this.order,
    deckId: deckId ?? this.deckId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category.name,
    'level': level.name,
    'front': front,
    'reading': reading,
    'romaji': romaji,
    'meaning': meaning,
    'example': example,
    'order': order,
    'deckId': deckId,
  };

  factory StudyCard.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    if (id.trim().isEmpty) {
      throw const FormatException('Card ID tidak boleh kosong.');
    }
    return StudyCard(
      id: id,
      category: CardCategory.values.byName(json['category'] as String),
      level: CardLevel.values.byName(json['level'] as String),
      front: json['front'] as String,
      reading: json['reading'] as String? ?? '',
      romaji: json['romaji'] as String? ?? '',
      meaning: json['meaning'] as String,
      example: json['example'] as String? ?? '',
      order: json['order'] as int,
      deckId: json['deckId'] as String? ?? '',
    );
  }
}

class CardProgress {
  CardProgress({
    required this.cardId,
    this.memorized = false,
    this.difficult = false,
    this.timesSeen = 0,
    this.lastSeen,
    this.fsrsState,
    this.fsrsStep,
    this.fsrsStability,
    this.fsrsDifficulty,
    this.fsrsDue,
    this.fsrsLastReview,
    this.fsrsIntroducedAt,
  });

  final String cardId;
  bool memorized;
  bool difficult;
  int timesSeen;
  DateTime? lastSeen;

  int? fsrsState;
  int? fsrsStep;
  double? fsrsStability;
  double? fsrsDifficulty;
  DateTime? fsrsDue;
  DateTime? fsrsLastReview;
  DateTime? fsrsIntroducedAt;

  bool get isNewForFsrs => fsrsState == null;

  Map<String, dynamic> toJson() => {
    'cardId': cardId,
    'memorized': memorized,
    'difficult': difficult,
    'timesSeen': timesSeen,
    'lastSeen': lastSeen?.toIso8601String(),
    if (fsrsState != null) 'fsrsState': fsrsState,
    if (fsrsStep != null) 'fsrsStep': fsrsStep,
    if (fsrsStability != null) 'fsrsStability': fsrsStability,
    if (fsrsDifficulty != null) 'fsrsDifficulty': fsrsDifficulty,
    if (fsrsDue != null) 'fsrsDue': fsrsDue!.toIso8601String(),
    if (fsrsLastReview != null)
      'fsrsLastReview': fsrsLastReview!.toIso8601String(),
    if (fsrsIntroducedAt != null)
      'fsrsIntroducedAt': fsrsIntroducedAt!.toIso8601String(),
  };

  factory CardProgress.fromJson(Map<String, dynamic> json) => CardProgress(
    cardId: json['cardId'] as String,
    memorized: json['memorized'] as bool? ?? false,
    difficult: json['difficult'] as bool? ?? false,
    timesSeen: json['timesSeen'] as int? ?? 0,
    lastSeen: json['lastSeen'] == null
        ? null
        : DateTime.parse(json['lastSeen'] as String),
    fsrsState: (json['fsrsState'] as num?)?.toInt(),
    fsrsStep: (json['fsrsStep'] as num?)?.toInt(),
    fsrsStability: (json['fsrsStability'] as num?)?.toDouble(),
    fsrsDifficulty: (json['fsrsDifficulty'] as num?)?.toDouble(),
    fsrsDue: json['fsrsDue'] == null
        ? null
        : DateTime.parse(json['fsrsDue'] as String),
    fsrsLastReview: json['fsrsLastReview'] == null
        ? null
        : DateTime.parse(json['fsrsLastReview'] as String),
    fsrsIntroducedAt: json['fsrsIntroducedAt'] == null
        ? null
        : DateTime.parse(json['fsrsIntroducedAt'] as String),
  );
}

class DailyLog {
  DailyLog({required this.date, this.cards = 0, this.questions = 0});

  final DateTime date;
  int cards;
  int questions;

  int get total => cards + questions;

  Map<String, dynamic> toJson() => {
    'date': _dateKey(date),
    'cards': cards,
    'questions': questions,
  };

  factory DailyLog.fromJson(Map<String, dynamic> json) => DailyLog(
    date: DateTime.parse(json['date'] as String),
    cards: json['cards'] as int? ?? 0,
    questions: json['questions'] as int? ?? 0,
  );
}

class Streak {
  Streak({this.current = 0, this.longest = 0, this.lastCompleted});

  int current;
  int longest;
  DateTime? lastCompleted;

  Map<String, dynamic> toJson() => {
    'current': current,
    'longest': longest,
    'lastCompleted': lastCompleted == null ? null : _dateKey(lastCompleted!),
  };

  factory Streak.fromJson(Map<String, dynamic> json) => Streak(
    current: json['current'] as int? ?? 0,
    longest: json['longest'] as int? ?? 0,
    lastCompleted: json['lastCompleted'] == null
        ? null
        : DateTime.parse(json['lastCompleted'] as String),
  );
}

class UserSettings {
  UserSettings({
    this.theme = AppTheme.dark,
    this.dailyTarget = 10,
    this.dailyTargetEnabled = true,
    this.nickname,
    this.showOnyomi = true,
    this.showExamples = true,
    this.flashcardTextSize = FlashcardTextSize.sedang,
    this.fsrsDesiredRetention = 0.9,
    this.fsrsNewCardsPerDay = 10,
    Map<String, CardFilter>? lastFilters,
    Map<String, SchedulerMode>? deckSchedulers,
  }) : lastFilters = lastFilters ?? {},
       deckSchedulers = deckSchedulers ?? {};

  AppTheme theme;
  int dailyTarget;
  bool dailyTargetEnabled;
  String? nickname;
  bool showOnyomi;
  bool showExamples;
  FlashcardTextSize flashcardTextSize;
  double fsrsDesiredRetention;
  int fsrsNewCardsPerDay;
  final Map<String, CardFilter> lastFilters;
  final Map<String, SchedulerMode> deckSchedulers;

  double get flashcardTextScale => switch (flashcardTextSize) {
    FlashcardTextSize.kecil => 0.8,
    FlashcardTextSize.sedang => 1.0,
    FlashcardTextSize.besar => 1.3,
  };

  SchedulerMode schedulerModeFor(String deckId) =>
      deckSchedulers[deckId] ?? SchedulerMode.manual;

  Map<String, dynamic> toJson() => {
    'theme': theme.name,
    'dailyTarget': dailyTarget,
    'dailyTargetEnabled': dailyTargetEnabled,
    'nickname': nickname,
    'showOnyomi': showOnyomi,
    'showExamples': showExamples,
    'flashcardTextSize': flashcardTextSize.name,
    'fsrsDesiredRetention': fsrsDesiredRetention,
    'fsrsNewCardsPerDay': fsrsNewCardsPerDay,
    'lastFilters': lastFilters.map((key, value) => MapEntry(key, value.name)),
    'deckSchedulers': deckSchedulers.map(
      (key, value) => MapEntry(key, value.name),
    ),
  };

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
    theme: AppTheme.values.byName(json['theme'] as String? ?? 'dark'),
    dailyTarget: json['dailyTarget'] as int? ?? 10,
    dailyTargetEnabled: json['dailyTargetEnabled'] as bool? ?? true,
    nickname: json['nickname'] as String?,
    showOnyomi: json['showOnyomi'] as bool? ?? true,
    showExamples: json['showExamples'] as bool? ?? true,
    flashcardTextSize: _parseFlashcardTextSize(json['flashcardTextSize']),
    fsrsDesiredRetention: (json['fsrsDesiredRetention'] as num?)?.toDouble() ?? 0.9,
    fsrsNewCardsPerDay: json['fsrsNewCardsPerDay'] as int? ?? 10,
    lastFilters: (json['lastFilters'] as Map<String, dynamic>? ?? {}).map(
      (key, value) => MapEntry(key, CardFilter.values.byName(value as String)),
    ),
    deckSchedulers:
        (json['deckSchedulers'] as Map<String, dynamic>? ?? {}).map(
          (key, value) =>
              MapEntry(key, _parseSchedulerMode(value)),
        ),
  );
}

SchedulerMode _parseSchedulerMode(Object? value) {
  for (final mode in SchedulerMode.values) {
    if (mode.name == value) return mode;
  }
  return SchedulerMode.manual;
}

FlashcardTextSize _parseFlashcardTextSize(Object? value) {
  for (final size in FlashcardTextSize.values) {
    if (size.name == value) return size;
  }
  return FlashcardTextSize.sedang;
}

class BackupData {
  BackupData({
    required this.exportedAt,
    required this.settings,
    required this.progress,
    required this.streak,
    required this.history,
    this.schemaVersion = 3,
    this.customDecks = const [],
    this.customCards = const [],
    this.cardOverrides = const [],
    this.deletedCardIds = const [],
    this.hiddenDeckIds = const [],
    this.groups = const [],
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final UserSettings settings;
  final List<CardProgress> progress;
  final Streak streak;
  final List<DailyLog> history;
  final List<StudyDeck> customDecks;
  final List<StudyCard> customCards;
  final List<StudyCard> cardOverrides;
  final List<String> deletedCardIds;
  final List<String> hiddenDeckIds;
  final List<StudyGroup> groups;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'exportedAt': exportedAt.toIso8601String(),
    'settings': settings.toJson(),
    'progress': progress.map((item) => item.toJson()).toList(),
    'streak': streak.toJson(),
    'history': history.map((item) => item.toJson()).toList(),
    'customDecks': customDecks.map((item) => item.toJson()).toList(),
    'customCards': customCards.map((item) => item.toJson()).toList(),
    'cardOverrides': cardOverrides.map((item) => item.toJson()).toList(),
    'deletedCardIds': deletedCardIds,
    'hiddenDeckIds': hiddenDeckIds,
    'groups': groups.map((item) => item.toJson()).toList(),
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupData.fromJson(Map<String, dynamic> json) {
    final version = json['schemaVersion'];
    if (version != 1 && version != 2 && version != 3) {
      throw const FormatException('Versi backup tidak didukung.');
    }
    return BackupData(
      schemaVersion: version as int,
      exportedAt: DateTime.parse(json['exportedAt'] as String),
      settings: UserSettings.fromJson(json['settings'] as Map<String, dynamic>),
      progress: (json['progress'] as List<dynamic>)
          .map((item) => CardProgress.fromJson(item as Map<String, dynamic>))
          .toList(),
      streak: Streak.fromJson(json['streak'] as Map<String, dynamic>),
      history: (json['history'] as List<dynamic>)
          .map((item) => DailyLog.fromJson(item as Map<String, dynamic>))
          .toList(),
      customDecks: _objectList(json['customDecks'], StudyDeck.fromJson),
      customCards: _objectList(json['customCards'], StudyCard.fromJson),
      cardOverrides: _objectList(json['cardOverrides'], StudyCard.fromJson),
      deletedCardIds: _stringList(json['deletedCardIds']),
      hiddenDeckIds: _stringList(json['hiddenDeckIds']),
      groups: _objectList(json['groups'], StudyGroup.fromJson),
    );
  }
}

List<T> _objectList<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return <T>[];
  return [
    for (final item in value)
      if (item is Map) parse(Map<String, dynamic>.from(item)),
  ];
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
