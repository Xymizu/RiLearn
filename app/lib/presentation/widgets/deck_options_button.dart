import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/navigation/app_router.dart';
import '../../data/repositories/study_store.dart';
import '../../domain/models/card_models.dart';

class DeckOptionsButton extends StatelessWidget {
  const DeckOptionsButton({required this.deck, super.key});

  final StudyDeck deck;

  Future<void> _delete(BuildContext context) async {
    final store = context.read<StudyStore>();
    final builtIn = deck.isBuiltIn;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          builtIn
              ? 'Sembunyikan kategori "${deck.name}"?'
              : 'Hapus kategori "${deck.name}"?',
        ),
        content: Text(
          builtIn
              ? 'Kategori bawaan akan disembunyikan dari daftar. '
                    'Kamu bisa memulihkannya di Pengaturan.'
              : 'Semua kartu dan progres di kategori ini akan dihapus '
                    'permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(builtIn ? 'Sembunyikan' : 'Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await store.deleteDeck(deck);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          builtIn
              ? 'Kategori "${deck.name}" disembunyikan.'
              : 'Kategori "${deck.name}" dihapus.',
        ),
      ),
    );
  }

  Future<void> _configureScheduler(BuildContext context) async {
    final store = context.read<StudyStore>();
    var selected = store.schedulerModeFor(deck.id);
    final result = await showDialog<SchedulerMode>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Sistem ulangan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<SchedulerMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: SchedulerMode.manual,
                    label: Text('Normal'),
                  ),
                  ButtonSegment(value: SchedulerMode.fsrs, label: Text('FSRS')),
                ],
                selected: {selected},
                onSelectionChanged: (value) =>
                    setState(() => selected = value.first),
              ),
              const SizedBox(height: 12),
              Text(
                selected == SchedulerMode.fsrs
                    ? 'Kartu muncul sesuai jadwal FSRS: yang jatuh tempo '
                          'ditambah kartu baru sesuai batas harian.'
                    : 'Mode sekarang: tandai "sudah hafal" atau "susah" '
                          'secara manual tanpa penjadwalan.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    await store.setSchedulerMode(deck.id, result);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Mode ulangan "${deck.name}" diperbarui.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Opsi kategori',
      onSelected: (value) {
        if (value == 'edit') {
          Navigator.pushNamed(
            context,
            AppRoutes.deckEditor,
            arguments: {'deckId': deck.id},
          );
        } else if (value == 'scheduler') {
          _configureScheduler(context);
        } else if (value == 'delete') {
          _delete(context);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18),
              SizedBox(width: 10),
              Text('Kelola kartu'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'scheduler',
          child: Row(
            children: [
              Icon(Icons.event_repeat, size: 18),
              SizedBox(width: 10),
              Text('Sistem ulangan'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 18),
              SizedBox(width: 10),
              Text('Hapus kategori'),
            ],
          ),
        ),
      ],
    );
  }
}
