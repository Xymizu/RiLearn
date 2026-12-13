import 'package:fsrs/fsrs.dart';

import '../../domain/models/card_models.dart';

enum ReviewRating { again, hard, good, easy }

extension ReviewRatingLabel on ReviewRating {
  String get label => switch (this) {
    ReviewRating.again => 'Lagi',
    ReviewRating.hard => 'Sulit',
    ReviewRating.good => 'Bagus',
    ReviewRating.easy => 'Mudah',
  };
}

class FsrsSchedulerService {
  FsrsSchedulerService({double desiredRetention = 0.9})
    : _scheduler = Scheduler(
        desiredRetention: desiredRetention,
        enableFuzzing: false,
      );

  final Scheduler _scheduler;

  static const int _cardId = 0;

  Card cardFor(CardProgress progress) {
    if (progress.isNewForFsrs) {
      return Card(
        cardId: _cardId,
        due: (progress.fsrsDue ?? DateTime.now()).toUtc(),
      );
    }
    return Card(
      cardId: _cardId,
      state: State.fromValue(progress.fsrsState!),
      step: progress.fsrsStep,
      stability: progress.fsrsStability,
      difficulty: progress.fsrsDifficulty,
      due: (progress.fsrsDue ?? DateTime.now()).toUtc(),
      lastReview: progress.fsrsLastReview?.toUtc(),
    );
  }

  void applyTo(CardProgress progress, Card card) {
    progress.fsrsState = card.state.value;
    progress.fsrsStep = card.step;
    progress.fsrsStability = card.stability;
    progress.fsrsDifficulty = card.difficulty;
    progress.fsrsDue = card.due.toUtc();
    progress.fsrsLastReview = card.lastReview?.toUtc();
  }

  Card review(CardProgress progress, ReviewRating rating, {DateTime? now}) {
    final reviewedAt = (now ?? DateTime.now()).toUtc();
    final result = _scheduler.reviewCard(
      cardFor(progress),
      _ratingFor(rating),
      reviewDateTime: reviewedAt,
    );
    applyTo(progress, result.card);
    progress.fsrsIntroducedAt ??= reviewedAt;
    return result.card;
  }

  bool isDue(CardProgress progress, DateTime now) {
    if (progress.isNewForFsrs) return true;
    final due = progress.fsrsDue;
    if (due == null) return true;
    return !due.isAfter(now.toUtc());
  }

  bool isGraduated(CardProgress progress) =>
      progress.fsrsState == State.review.value;

  DateTime previewDue(CardProgress progress, ReviewRating rating, {DateTime? now}) {
    final reviewedAt = (now ?? DateTime.now()).toUtc();
    return _scheduler
        .reviewCard(cardFor(progress), _ratingFor(rating), reviewDateTime: reviewedAt)
        .card
        .due;
  }

  static Rating _ratingFor(ReviewRating rating) => switch (rating) {
    ReviewRating.again => Rating.again,
    ReviewRating.hard => Rating.hard,
    ReviewRating.good => Rating.good,
    ReviewRating.easy => Rating.easy,
  };
}
