import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../domain/models/card_models.dart';
import '../sources/csv_card_loader.dart';

class CsvImportRequest {
  const CsvImportRequest({
    required this.bytes,
    required this.category,
    required this.level,
    required this.sourceName,
  });

  final Uint8List bytes;
  final CardCategory category;
  final CardLevel level;
  final String sourceName;
}

class CsvImportResult {
  const CsvImportResult._({required this.cards, this.error});

  const CsvImportResult.success(List<StudyCard> cards) : this._(cards: cards);

  const CsvImportResult.failure(String error)
    : this._(cards: const [], error: error);

  final List<StudyCard> cards;
  final String? error;

  bool get hasError => error != null;
}

Future<CsvImportResult> parseCsvInBackground(CsvImportRequest request) =>
    compute(_parseCsv, request);

CsvImportResult _parseCsv(CsvImportRequest request) {
  final String content;
  try {
    content = utf8.decode(request.bytes);
  } on FormatException {
    return const CsvImportResult.failure('File harus berformat teks UTF-8.');
  }
  if (content.trim().isEmpty) {
    return const CsvImportResult.failure('File CSV tidak berisi data.');
  }
  try {
    final cards = const CsvCardLoader().parse(
      content: content,
      category: request.category,
      level: request.level,
      sourceName: request.sourceName,
    );
    return CsvImportResult.success(cards);
  } on FormatException catch (error) {
    return CsvImportResult.failure(error.message.toString());
  }
}
