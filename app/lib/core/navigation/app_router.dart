import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/onboarding_repository.dart';
import '../../data/repositories/study_store.dart';
import '../../domain/models/card_models.dart';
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
  static Route<void>? onGenerateRoute(RouteSettings settings) {
    final builder = switch (settings.name) {
      AppRoutes.onboarding => (BuildContext context) => OnboardingPage(
        onCompleted: (nickname) {
          context.read<OnboardingRepository>().complete();
          final store = context.read<StudyStore>();
          store.settings.nickname = nickname;
          store.save();
        },
      ),
      AppRoutes.dashboard => (_) => DashboardPage(
        nickname: settings.arguments as String?,
      ),
      AppRoutes.decks => (_) => const DecksPage(),
      AppRoutes.flashcard => (_) => FlashcardPage(
        category: (settings.arguments as Map?)?['category'] as CardCategory?,
        level: (settings.arguments as Map?)?['level'] as CardLevel?,
        deckId: (settings.arguments as Map?)?['deckId'] as String?,
      ),
      AppRoutes.settings => (_) => const SettingsPage(),
      AppRoutes.backupRestore => (_) => const BackupRestorePage(),
      AppRoutes.importCsv => (_) => const ImportCsvPage(),
      AppRoutes.deckEditor => (_) => DeckEditorPage(
        deckId: (settings.arguments as Map?)?['deckId'] as String?,
      ),
      AppRoutes.cardEditor => (_) => CardEditorPage(
        deckId: (settings.arguments as Map?)?['deckId'] as String?,
        cardId: (settings.arguments as Map?)?['cardId'] as String?,
      ),
      AppRoutes.groups => (_) => const GroupsPage(),
      AppRoutes.groupEditor => (_) => GroupEditorPage(
        groupId: (settings.arguments as Map?)?['groupId'] as String?,
      ),
      AppRoutes.groupDetail => (_) => GroupDetailPage(
        groupId: (settings.arguments as Map?)?['groupId'] as String?,
      ),
      AppRoutes.deckPicker => (_) => DeckPickerPage(
        groupId: (settings.arguments as Map?)?['groupId'] as String?,
      ),
      AppRoutes.blocker => (_) => const BlockerSettingsPage(),
      _ => (_) => const PlaceholderPage(
        title: 'Halaman tidak ditemukan',
        description: 'Rute yang diminta tidak tersedia.',
      ),
    };

    return MaterialPageRoute<void>(settings: settings, builder: builder);
  }
}
