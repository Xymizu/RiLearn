import 'package:flutter/material.dart';

import '../../core/navigation/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../data/repositories/study_store.dart';
import '../../domain/models/card_models.dart';

class GroupsPage extends StatelessWidget {
  const GroupsPage({required this.store, super.key});

  final StudyStore store;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, child) {
        final palette = AppPalette.of(context);
        final textTheme = Theme.of(context).textTheme;
        final groups = store.groups;
        return Scaffold(
          appBar: AppBar(title: const Text('Grup deck')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.groupEditor),
            icon: const Icon(Icons.add),
            label: const Text('Buat grup'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (groups.isEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Belum ada grup. Buat grup pertamamu.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Grup mengategorikan deck, bukan menggabungkan '
                        'kartunya.',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              for (final group in groups)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _GroupTile(store: store, group: group),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.store, required this.group});

  final StudyStore store;
  final StudyGroup group;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final decks = store.visibleDecksForGroup(group);
    final total = store.cardCountForGroup(group);
    final done = store.memorizedCountForGroup(group);
    final percent = total == 0 ? 0 : done * 100 ~/ total;
    final color = _parseColor(group.colorHex);
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: (color ?? palette.primary).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.row),
          ),
          child: Icon(Icons.folder_outlined, color: color ?? palette.primary),
        ),
        title: Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${decks.length} deck · $percent% ($done/$total kartu)',
            style: textTheme.bodySmall?.copyWith(color: palette.textSecondary),
          ),
        ),
        trailing: Icon(Icons.chevron_right, color: palette.textSecondary),
        onTap: () => Navigator.pushNamed(
          context,
          AppRoutes.groupDetail,
          arguments: {'groupId': group.id},
        ),
      ),
    );
  }

  Color? _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }
}
