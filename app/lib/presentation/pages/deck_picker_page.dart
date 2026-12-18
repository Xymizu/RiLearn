import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/repositories/study_store.dart';
import '../../domain/models/card_models.dart';

class DeckPickerPage extends StatefulWidget {
  const DeckPickerPage({this.groupId, super.key});

  final String? groupId;

  @override
  State<DeckPickerPage> createState() => _DeckPickerPageState();
}

class _DeckPickerPageState extends State<DeckPickerPage> {
  final _search = TextEditingController();
  final Set<String> _selected = <String>{};
  String _query = '';
  CardCategory? _category;
  CardLevel? _level;
  bool _busy = false;

  StudyStore get _store => context.read<StudyStore>();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String deckId) {
    setState(() {
      if (_selected.contains(deckId)) {
        _selected.remove(deckId);
      } else {
        _selected.add(deckId);
      }
    });
  }

  Future<void> _save(StudyGroup group) async {
    if (_selected.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() => _busy = true);
    await _store.addDecksToGroup(group, _selected);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final group = widget.groupId == null
        ? null
        : _store.groupById(widget.groupId!);
    if (group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tambah deck')),
        body: const Center(child: Text('Grup tidak ditemukan.')),
      );
    }
    final query = _query.trim().toLowerCase();
    final decks = _store.visibleDecks.where((deck) {
      if (group.deckIds.contains(deck.id)) return false;
      if (_category != null && deck.category != _category) return false;
      if (_level != null && deck.level != _level) return false;
      if (query.isEmpty) return true;
      return deck.name.toLowerCase().contains(query);
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Tambah deck'),
            Text(
              group.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(
                  labelText: 'Cari deck',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final category in <CardCategory?>[
                    null,
                    CardCategory.kotoba,
                    CardCategory.kanji,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_categoryLabel(category)),
                        selected: _category == category,
                        onSelected: (_) => setState(() => _category = category),
                      ),
                    ),
                  const SizedBox(width: 8),
                  for (final level in <CardLevel?>[
                    null,
                    CardLevel.n5,
                    CardLevel.n4,
                    CardLevel.n3,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_levelLabel(level)),
                        selected: _level == level,
                        onSelected: (_) => setState(() => _level = level),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: decks.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          group.deckIds.isEmpty && query.isEmpty
                              ? 'Semua deck sudah ada di grup ini.'
                              : 'Deck tidak ditemukan.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: decks.length,
                      itemBuilder: (context, index) {
                        final deck = decks[index];
                        final count = _store.cardsForDeck(deck).length;
                        final selected = _selected.contains(deck.id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: EdgeInsets.zero,
                            child: CheckboxListTile(
                              value: selected,
                              onChanged: (_) => _toggle(deck.id),
                              controlAffinity: ListTileControlAffinity.trailing,
                              contentPadding: const EdgeInsets.fromLTRB(
                                16,
                                4,
                                8,
                                4,
                              ),
                              title: Text(deck.name),
                              subtitle: Text(
                                '$count kartu · ${_categoryLabel(deck.category)}'
                                ' ${_levelLabel(deck.level)}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: palette.surface1,
            border: Border(top: BorderSide(color: palette.divider)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_selected.length} deck dipilih',
                style: textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                label: _busy ? 'Menyimpan…' : 'Tambahkan (${_selected.length})',
                onPressed: _busy ? null : () => _save(group),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _categoryLabel(CardCategory? category) => switch (category) {
    null => 'Semua jenis',
    CardCategory.kotoba => 'Kotoba',
    CardCategory.kanji => 'Kanji',
  };

  String _levelLabel(CardLevel? level) => switch (level) {
    null => 'Semua level',
    CardLevel.n5 => 'N5',
    CardLevel.n4 => 'N4',
    CardLevel.n3 => 'N3',
  };
}
