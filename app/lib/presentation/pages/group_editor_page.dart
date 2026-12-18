import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/navigation/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/repositories/study_store.dart';

class GroupEditorPage extends StatefulWidget {
  const GroupEditorPage({this.groupId, super.key});

  final String? groupId;

  @override
  State<GroupEditorPage> createState() => _GroupEditorPageState();
}

class _GroupEditorPageState extends State<GroupEditorPage> {
  static const _colors = <String>[
    '#0A6CFF',
    '#2ECC8F',
    '#F5B544',
    '#FF5A6A',
    '#A855F7',
    '#14B8A6',
  ];

  final _name = TextEditingController();
  final _description = TextEditingController();
  String? _colorHex;
  String? _error;
  bool _busy = false;
  bool _initialized = false;

  StudyStore get _store => context.read<StudyStore>();

  @override
  void initState() {
    super.initState();
    final group = widget.groupId == null
        ? null
        : _store.groupById(widget.groupId!);
    if (group != null) {
      _name.text = group.name;
      _description.text = group.description;
      _colorHex = group.colorHex;
    }
    _initialized = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.groupId == null) {
        final group = await _store.createGroup(
          name: _name.text,
          description: _description.text,
          colorHex: _colorHex,
        );
        if (!mounted) return;
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.groupDetail,
          arguments: {'groupId': group.id},
        );
      } else {
        final group = _store.groupById(widget.groupId!);
        if (group == null) {
          setState(() {
            _busy = false;
            _error = 'Grup tidak ditemukan.';
          });
          return;
        }
        await _store.updateGroup(
          group,
          name: _name.text,
          description: _description.text,
          colorHex: _colorHex,
        );
        if (!mounted) return;
        Navigator.pop(context);
      }
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final editing = widget.groupId != null;
    final group = editing ? _store.groupById(widget.groupId!) : null;
    if (editing && group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit grup')),
        body: const Center(child: Text('Grup tidak ditemukan.')),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit grup' : 'Buat grup')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _name,
                  maxLength: 40,
                  autofocus: !editing,
                  decoration: const InputDecoration(
                    labelText: 'Nama grup',
                    hintText: 'Contoh: Bahasa Jepang',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi (opsional)',
                    hintText: 'Contoh: Kumpulan deck dasar bahasa Jepang',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Warna', style: textTheme.titleSmall),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ColorOption(
                      color: null,
                      selected: _colorHex == null,
                      onTap: () => setState(() => _colorHex = null),
                    ),
                    for (final hex in _colors)
                      _ColorOption(
                        color: _parseColor(hex),
                        selected: _colorHex == hex,
                        onTap: () => setState(() => _colorHex = hex),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            AppCard(
              variant: AppCardVariant.inset,
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, color: palette.danger, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _error!,
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: _busy
                ? 'Menyimpan…'
                : (editing ? 'Simpan perubahan' : 'Buat grup'),
            onPressed: _busy ? null : _save,
          ),
          const SizedBox(height: 16),
          Text(
            'Setelah grup dibuat kamu dapat menambahkan deck dari halaman '
            'detail grup. Deck dan kartunya tidak digabung.',
            style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
          ),
        ],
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

class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color ?? palette.surface3,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? palette.primary : palette.borderSubtle,
            width: selected ? 3 : 1,
          ),
        ),
        child: color == null
            ? Icon(Icons.block, size: 18, color: palette.textMuted)
            : selected
            ? const Icon(Icons.check, size: 20, color: Colors.white)
            : null,
      ),
    );
  }
}
