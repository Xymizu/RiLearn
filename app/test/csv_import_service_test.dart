import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/data/services/csv_import_service.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parseCsvInBackground membaca CSV di luar UI thread', () async {
    final result = await parseCsvInBackground(
      CsvImportRequest(
        bytes: Uint8List.fromList(
          utf8.encode('猫 (ねこ),kucing\n犬 (いぬ),anjing\n'),
        ),
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        sourceName: 'bab1.csv',
      ),
    );

    expect(result.hasError, isFalse);
    expect(result.cards, hasLength(2));
    expect(result.cards.first.front, '猫');
    expect(result.cards.first.reading, 'ねこ');
    expect(result.cards.last.meaning, 'anjing');
  });

  test('parseCsvInBackground melaporkan file bukan UTF-8', () async {
    final result = await parseCsvInBackground(
      CsvImportRequest(
        bytes: Uint8List.fromList([0xFF, 0xFE, 0xFD]),
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        sourceName: 'rusak.csv',
      ),
    );

    expect(result.hasError, isTrue);
    expect(result.error, 'File harus berformat teks UTF-8.');
    expect(result.cards, isEmpty);
  });

  test('parseCsvInBackground menolak file kosong dan format salah', () async {
    final empty = await parseCsvInBackground(
      CsvImportRequest(
        bytes: Uint8List.fromList(utf8.encode('  \n')),
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        sourceName: 'kosong.csv',
      ),
    );
    expect(empty.error, 'File CSV tidak berisi data.');

    final invalid = await parseCsvInBackground(
      CsvImportRequest(
        bytes: Uint8List.fromList(utf8.encode('satu kolom saja\n')),
        category: CardCategory.kotoba,
        level: CardLevel.n5,
        sourceName: 'salah.csv',
      ),
    );
    expect(invalid.hasError, isTrue);
    expect(invalid.error, contains('salah.csv baris 1'));
  });
}
