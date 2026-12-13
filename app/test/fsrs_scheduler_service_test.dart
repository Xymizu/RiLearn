import 'package:flutter_test/flutter_test.dart';
import 'package:jpnarabu_app/data/services/fsrs_scheduler_service.dart';
import 'package:jpnarabu_app/domain/models/card_models.dart';

void main() {
  final now = DateTime.utc(2026, 1, 1, 8);

  test('kartu baru dinilai lalu tidak lagi due', () {
    final service = FsrsSchedulerService();
    final progress = CardProgress(cardId: 'a');

    expect(service.isDue(progress, now), isTrue);

    service.review(progress, ReviewRating.good, now: now);

    expect(progress.isNewForFsrs, isFalse);
    expect(progress.fsrsIntroducedAt, now);
    expect(progress.fsrsDue, isNotNull);
    expect(progress.fsrsDue!.isAfter(now), isTrue);
    expect(service.isDue(progress, now), isFalse);
  });

  test('rating again pada kartu review membuat relearning', () {
    final service = FsrsSchedulerService();
    final progress = CardProgress(cardId: 'b');

    service.review(progress, ReviewRating.good, now: now);
    service.review(
      progress,
      ReviewRating.good,
      now: now.add(const Duration(minutes: 10)),
    );
    expect(progress.fsrsState, 2);

    final later = progress.fsrsDue!.add(const Duration(days: 1));
    service.review(progress, ReviewRating.again, now: later);

    expect(progress.fsrsState, 3);
  });

  test('preview due tidak mengubah progres', () {
    final service = FsrsSchedulerService();
    final progress = CardProgress(cardId: 'c');

    final due = service.previewDue(progress, ReviewRating.easy, now: now);

    expect(due.isAfter(now), isTrue);
    expect(progress.fsrsState, isNull);
    expect(progress.fsrsDue, isNull);
  });

  test('CardProgress round-trip menyimpan field FSRS', () {
    final progress = CardProgress(cardId: 'x')
      ..fsrsState = 2
      ..fsrsStability = 3.5
      ..fsrsDifficulty = 4.25
      ..fsrsDue = DateTime.utc(2026, 2, 1)
      ..fsrsLastReview = DateTime.utc(2026, 1, 1)
      ..fsrsIntroducedAt = DateTime.utc(2026, 1, 1);

    final restored = CardProgress.fromJson(progress.toJson());

    expect(restored.fsrsState, 2);
    expect(restored.fsrsStability, 3.5);
    expect(restored.fsrsDifficulty, 4.25);
    expect(restored.fsrsDue, DateTime.utc(2026, 2, 1));
    expect(restored.fsrsIntroducedAt, DateTime.utc(2026, 1, 1));
  });
}
