import 'package:flutter/material.dart';

import '../../core/navigation/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../data/repositories/study_store.dart';
import '../../domain/models/card_models.dart';

class GroupDetailPage extends StatelessWidget {
  const GroupDetailPage({required this.store, this.groupId, super.key});

  final StudyStore store;
  final String? groupId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, child) {
        final group = groupId == null ? null : store.groupById(groupId!);
        if (group == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail grup')),
            body: const Center(child: Text('Grup tidak ditemukan.')),
          );
        }
        final palette = AppPalette.of(context);
        final textTheme = Theme.of(context).textTheme;
        final decks = store.decksForGroup(group);
        final total = store.cardCountForGroup(group);
        final done = store.memorizedCountForGroup(group);
        final percent = total == 0 ? 0 : done * 100 ~/ total;
        return Scaffold(
          appBar: AppBar(
            title: Text(group.name),
            actions: [
              IconButton(
                tooltip: 'Edit grup',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.groupEditor,
                  arguments: {'groupId': group.id},
                ),
              ),
              IconButton(
                tooltip: 'Hapus grup',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confirmDelete(context, group),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (group.description.isNotEmpty) ...[
                      Text(
                        group.description,
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      '${decks.length} deck · $percent%',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : done / total,
                        minHeight: 8,
                        backgroundColor: palette.surface2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '$done dari $total kartu sudah hafal',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.deckPicker,
                    arguments: {'groupId': group.id},
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah deck'),
                ),
              ),
              const SizedBox(height: 20),
              Text('Deck di grup', style: textTheme.titleLarge),
              const SizedBox(height: 8),
              if (decks.isEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Grup ini belum memiliki deck. Tambahkan deck untuk '
                        'mengelompokkannya.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              for (final deck in decks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _GroupDeckTile(store: store, group: group, deck: deck),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, StudyGroup group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus grup?'),
        content: Text(
          'Hapus grup "${group.name}"? Deck dan kartu tidak akan terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await store.deleteGroup(group);
    if (context.mounted) Navigator.pop(context);
  }
}

class _GroupDeckTile extends StatelessWidget {
  const _GroupDeckTile({
    required this.store,
    required this.group,
    required this.deck,
  });

  final StudyStore store;
  final StudyGroup group;
  final StudyDeck deck;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final cards = store.cardsForDeck(deck);
    final done = store.memorizedCountFor(cards);
    final percent = cards.isEmpty ? 0 : done * 100 ~/ cards.length;
    final hidden = store.hiddenDeckIds.contains(deck.id);
    final color = _parseColor(group.colorHex);
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: (color ?? palette.primary).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.row),
          ),
          child: Icon(
            Icons.style_outlined,
            color: color ?? palette.primary,
            size: 20,
          ),
        ),
        title: Text(deck.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${hidden ? 'Disembunyikan · ' : ''}'
            '$percent% · $done/${cards.length} kartu',
            style: textTheme.bodySmall?.copyWith(color: palette.textSecondary),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Keluarkan dari grup',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => store.removeDeckFromGroup(group, deck.id),
            ),
            Icon(Icons.chevron_right, color: palette.textSecondary),
          ],
        ),
        onTap: () => Navigator.pushNamed(
          context,
          AppRoutes.flashcard,
          arguments: {
            'category': deck.category,
            'level': deck.level,
            'deckId': deck.id,
          },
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
