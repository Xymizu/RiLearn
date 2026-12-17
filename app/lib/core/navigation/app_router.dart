import 'package:flutter/material.dart';

import '../../data/repositories/onboarding_repository.dart';
import '../../data/repositories/study_store.dart';
import '../../data/services/blocker_bridge.dart';
import '../../domain/models/card_models.dart';
import '../theme/theme_controller.dart';
import '../../presentation/pages/backup_restore_page.dart';
import '../../presentation/pages/blocker_settings_page.dart';
import '../../presentation/pages/card_editor_page.dart';
import '../../presentation/pages/dashboard_page.dart';
import '../../presentation/pages/deck_editor_page.dart';
import '../../presentation/pages/deck_picker_page.dart';
import '../../presentation/pages/decks_page.dart';
import '../../presentation/pages/flashcard_page.dart';
import '../../presentation/pages/group_detail_page.dart';
import '../../presentation/pages/group_editor_page.dart';
import '../../presentation/pages/groups_page.dart';
import '../../presentation/pages/import_csv_page.dart';
import '../../presentation/pages/onboarding_page.dart';
import '../../presentation/pages/placeholder_page.dart';
import '../../presentation/pages/settings_page.dart';

abstract final class AppRoutes {
  static const onboarding = '/onboarding';
  static const dashboard = '/dashboard';
  static const decks = '/decks';
  static const flashcard = '/flashcard';
  static const settings = '/settings';
  static const backupRestore = '/backup-restore';
  static const importCsv = '/import-csv';
  static const deckEditor = '/deck-editor';
  static const cardEditor = '/card-editor';
  static const groups = '/groups';
  static const groupEditor = '/group-editor';
  static const groupDetail = '/group-detail';
  static const deckPicker = '/deck-picker';
  static const blocker = '/blocker';
}

abstract final class AppRouter {
  static Route<void>? onGenerateRoute(
    RouteSettings settings,
    OnboardingRepository onboardingRepository,
    ThemeController themeController,
    StudyStore store,
  ) {
    final builder = switch (settings.name) {
      AppRoutes.onboarding => (_) => OnboardingPage(
        onCompleted: (nickname) {
          onboardingRepository.complete();
          store.settings.nickname = nickname;
          store.save();
        },
      ),
      AppRoutes.dashboard => (_) => DashboardPage(
        store: store,
        nickname: settings.arguments as String?,
      ),
      AppRoutes.decks => (_) => DecksPage(store: store),
      AppRoutes.flashcard => (_) => FlashcardPage(
        store: store,
        category: (settings.arguments as Map?)?['category'] as CardCategory?,
        level: (settings.arguments as Map?)?['level'] as CardLevel?,
        deckId: (settings.arguments as Map?)?['deckId'] as String?,
      ),
      AppRoutes.settings => (_) => SettingsPage(
        store: store,
        themeController: themeController,
      ),
      AppRoutes.backupRestore => (_) => BackupRestorePage(store: store),
      AppRoutes.importCsv => (_) => ImportCsvPage(store: store),
      AppRoutes.deckEditor => (_) => DeckEditorPage(
        store: store,
        deckId: (settings.arguments as Map?)?['deckId'] as String?,
      ),
      AppRoutes.cardEditor => (_) => CardEditorPage(
        store: store,
        deckId: (settings.arguments as Map?)?['deckId'] as String?,
        cardId: (settings.arguments as Map?)?['cardId'] as String?,
      ),
      AppRoutes.groups => (_) => GroupsPage(store: store),
      AppRoutes.groupEditor => (_) => GroupEditorPage(
        store: store,
        groupId: (settings.arguments as Map?)?['groupId'] as String?,
      ),
      AppRoutes.groupDetail => (_) => GroupDetailPage(
        store: store,
        groupId: (settings.arguments as Map?)?['groupId'] as String?,
      ),
      AppRoutes.deckPicker => (_) => DeckPickerPage(
        store: store,
        groupId: (settings.arguments as Map?)?['groupId'] as String?,
      ),
      AppRoutes.blocker => (_) => BlockerSettingsPage(
        store: store,
        bridge: MethodChannelBlockerBridge(),
      ),
      _ => (_) => const PlaceholderPage(
        title: 'Halaman tidak ditemukan',
        description: 'Rute yang diminta tidak tersedia.',
      ),
    };

    return MaterialPageRoute<void>(settings: settings, builder: builder);
  }
}
