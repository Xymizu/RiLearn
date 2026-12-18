import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/repositories/study_store.dart';
import '../../data/services/csv_import_service.dart';
import '../../domain/models/card_models.dart';

class ImportCsvPage extends StatefulWidget {
  const ImportCsvPage({super.key});

  @override
  State<ImportCsvPage> createState() => _ImportCsvPageState();
}

class _ImportCsvPageState extends State<ImportCsvPage> {
  final _name = TextEditingController();
  CardCategory _category = CardCategory.kotoba;
  CardLevel _level = CardLevel.n5;
  String? _fileName;
  Uint8List? _bytes;
  List<StudyCard> _parsedCards = const [];
  String? _error;
  bool _busy = false;
  bool _parsing = false;
  int _parseGeneration = 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    if (_busy || _parsing) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
      withData: true,
    );
    if (!mounted) return;
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      _clearFileWithError('File tidak bisa dibaca. Coba pilih file lain.');
      return;
    }
    if (bytes.length > 5 * 1024 * 1024) {
      _clearFileWithError(
        'Ukuran file melebihi 5 MB. Pecah file lalu impor ulang.',
      );
      return;
    }
    setState(() {
      _fileName = file.name;
      _bytes = bytes;
      _parsedCards = const [];
      _error = null;
    });
    await _parseCsv();
  }

  void _clearFileWithError(String message) {
    _parseGeneration++;
    setState(() {
      _fileName = null;
      _bytes = null;
      _parsedCards = const [];
      _parsing = false;
      _error = message;
    });
  }

  void _setError(String message, {bool clearCards = true}) {
    setState(() {
      _error = message;
      if (clearCards) _parsedCards = const [];
    });
  }

  Future<void> _parseCsv() async {
    final bytes = _bytes;
    if (bytes == null) {
      _setError('Pilih file CSV terlebih dahulu.');
      return;
    }
    final generation = ++_parseGeneration;
    setState(() {
      _parsing = true;
      _error = null;
      _parsedCards = const [];
    });
    try {
      final result = await parseCsvInBackground(
        CsvImportRequest(
          bytes: bytes,
          category: _category,
          level: _level,
          sourceName: _fileName ?? 'file.csv',
        ),
      );
      if (!mounted || generation != _parseGeneration) return;
      setState(() {
        _parsing = false;
        if (result.hasError) {
          _parsedCards = const [];
          _error = result.error;
        } else {
          _parsedCards = result.cards;
          _error = null;
        }
      });
    } on Object {
      if (!mounted || generation != _parseGeneration) return;
      setState(() {
        _parsing = false;
        _parsedCards = const [];
        _error = 'Gagal membaca CSV. Coba file lain.';
      });
    }
  }

  Future<void> _changeCategory(CardCategory? value) async {
    if (value == null || value == _category || _busy || _parsing) return;
    setState(() => _category = value);
    if (_bytes != null) await _parseCsv();
  }

  Future<void> _changeLevel(CardLevel? value) async {
    if (value == null || value == _level || _busy || _parsing) return;
    setState(() => _level = value);
    if (_bytes != null) await _parseCsv();
  }

  Future<void> _import() async {
    final store = context.read<StudyStore>();
    final name = _name.text.trim();
    if (_bytes == null) {
      _setError('Pilih file CSV terlebih dahulu.', clearCards: false);
      return;
    }
    if (name.isEmpty) {
      _setError('Nama kategori wajib diisi.', clearCards: false);
      return;
    }
    if (_parsing) return;
    if (_parsedCards.isEmpty) {
      await _parseCsv();
      if (!mounted || _parsing || _parsedCards.isEmpty) return;
    }
    final cards = _parsedCards;
    final category = _category;
    final level = _level;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Impor kategori?'),
        content: Text(
          'Kategori "$name" akan dibuat dengan ${cards.length} kartu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Impor'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final deck = await store.importDeckFromCards(
        name: name,
        category: category,
        level: level,
        cards: cards,
      );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Kategori "${deck.name}" berhasil diimpor '
            '(${cards.length} kartu).',
          ),
        ),
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message.toString();
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Import gagal. Periksa file lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Impor CSV')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('File CSV', style: textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  _fileName ?? 'Belum ada file dipilih.',
                  style: textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                if (_parsing) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Membaca CSV…',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy || _parsing ? null : _pickFile,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Pilih file CSV'),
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
                TextField(
                  controller: _name,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Nama kategori',
                    hintText: 'Contoh: Kotoba Bab 1',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<CardCategory>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Jenis'),
                  items: const [
                    DropdownMenuItem(
                      value: CardCategory.kotoba,
                      child: Text('Kotoba'),
                    ),
                    DropdownMenuItem(
                      value: CardCategory.kanji,
                      child: Text('Kanji'),
                    ),
                  ],
                  onChanged: _busy || _parsing
                      ? null
                      : (value) => unawaited(_changeCategory(value)),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<CardLevel>(
                  initialValue: _level,
                  decoration: const InputDecoration(labelText: 'Level'),
                  items: const [
                    DropdownMenuItem(value: CardLevel.n5, child: Text('N5')),
                    DropdownMenuItem(value: CardLevel.n4, child: Text('N4')),
                    DropdownMenuItem(value: CardLevel.n3, child: Text('N3')),
                  ],
                  onChanged: _busy || _parsing
                      ? null
                      : (value) => unawaited(_changeLevel(value)),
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
          if (_parsedCards.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_parsedCards.length} kartu terdeteksi',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final card in _parsedCards.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        [
                          card.front,
                          if (card.reading.isNotEmpty) card.reading,
                          card.meaning,
                        ].join(' · '),
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  if (_parsedCards.length > 5)
                    Text(
                      'dan ${_parsedCards.length - 5} kartu lainnya…',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            onPressed: _busy || _parsing ? null : _import,
            label: _busy ? 'Mengimpor…' : (_parsing ? 'Membaca CSV…' : 'Impor'),
          ),
          const SizedBox(height: 16),
          Text(
            'Format CSV sama seperti file bawaan: dua kolom tanpa header. '
            'Kotoba: kata (kanji),arti. Kanji: kanji,bacaan — arti. '
            'Simpan file sebagai UTF-8.',
            style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
          ),
        ],
      ),
    );
  }
}
