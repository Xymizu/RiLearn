import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../data/repositories/study_store.dart';
import '../../data/services/blocker_bridge.dart';
import '../../data/services/fsrs_scheduler_service.dart';
import '../../domain/models/blocker_models.dart';
import '../../domain/models/card_models.dart';

class GatePage extends StatefulWidget {
  const GatePage({
    required this.store,
    required this.config,
    required this.bridge,
    this.clock,
    super.key,
  });

  final StudyStore store;
  final GateLaunchConfig config;
  final GateBridge bridge;
  final DateTime Function()? clock;

  @override
  State<GatePage> createState() => _GatePageState();
}

class _GatePageState extends State<GatePage> {
  final Random _random = Random();

  StudyDeck? _deck;
  List<StudyCard> _queue = [];
  int _index = 0;
  bool _isBack = false;
  int _reviewed = 0;
  bool _finished = false;
  Timer? _ticker;
  late final DateTime _startedAt;
  Duration _elapsed = Duration.zero;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  GateTargetType get _targetType => widget.config.targetType;
  int get _targetCards => widget.config.targetCards;
  int get _targetMinutes => widget.config.targetMinutes;

  StudyCard? get _current =>
      _queue.isEmpty ? null : _queue[_index % _queue.length];

  bool get _fsrsMode =>
      _deck != null &&
      widget.store.schedulerModeFor(_deck!.id) == SchedulerMode.fsrs;

  @override
  void initState() {
    super.initState();
    _startedAt = _now();
    _deck = widget.store.deckById(widget.config.deckId);
    _buildQueue();
    widget.store.gateDeltaSink = (delta) {
      unawaited(widget.bridge.recordDelta(delta));
    };
    if (_targetType == GateTargetType.minutes) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    widget.store.gateDeltaSink = null;
    super.dispose();
  }

  void _buildQueue() {
    final deck = _deck;
    if (deck == null) return;
    final all = [...widget.store.cardsForDeck(deck)];
    List<StudyCard> pool;
    if (widget.store.schedulerModeFor(deck.id) == SchedulerMode.fsrs) {
      final due = widget.store.dueCardsForDeck(deck);
      pool = due.isNotEmpty ? [...due] : all;
    } else {
      pool = all;
    }
    pool.shuffle(_random);
    _queue = pool;
    _index = 0;
  }

  void _tick() {
    if (!mounted || _finished) return;
    final elapsed = _now().difference(_startedAt);
    setState(() => _elapsed = elapsed);
    if (_targetType == GateTargetType.minutes &&
        elapsed.inSeconds >= _targetMinutes * 60 &&
        _reviewed >= 1) {
      unawaited(_pass());
    }
  }

  void _advance() {
    _isBack = false;
    if (_queue.isEmpty) return;
    _index++;
    if (_index >= _queue.length) {
      _queue.shuffle(_random);
      _index = 0;
    }
  }

  Future<void> _rate(ReviewRating rating) async {
    final card = _current;
    if (card == null || _finished) return;
    await widget.store.reviewCard(card, rating);
    if (!mounted) return;
    setState(() {
      _reviewed++;
      _advance();
    });
    _checkCardTarget();
  }

  void _mark({bool? memorized, bool? difficult}) {
    final card = _current;
    if (card == null || _finished) return;
    final item = widget.store.progressFor(card.id);
    if (memorized != null) {
      item.memorized = memorized;
      if (memorized) item.difficult = false;
    }
    if (difficult != null) {
      item.difficult = difficult;
    }
    widget.store.recordCard(card);
    setState(() {
      _reviewed++;
      _advance();
    });
    _checkCardTarget();
  }

  void _checkCardTarget() {
    if (_targetType != GateTargetType.cards) return;
    if (_reviewed >= _targetCards) {
      unawaited(_pass());
    }
  }

  Future<void> _pass() async {
    if (_finished) return;
    _finished = true;
    _ticker?.cancel();
    if (mounted) setState(() {});
    await widget.bridge.passGate();
  }

  Future<void> _confirmGiveUp() async {
    if (_finished) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari gerbang?'),
        content: const Text('Kamu belum menyelesaikan hafalan hari ini.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjut'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.bridge.giveUp();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_confirmGiveUp());
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            widget.config.appLabel.isEmpty
                ? 'Gerbang hafalan'
                : widget.config.appLabel,
          ),
          actions: [
            TextButton(
              onPressed: _confirmGiveUp,
              child: const Text('Keluar'),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: _buildBody(palette),
        ),
        bottomNavigationBar: _finished || _current == null
            ? null
            : (_fsrsMode ? _buildFsrsBar() : _buildManualBar()),
      ),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_finished) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Hafalan selesai. Membuka aplikasi...'),
        ),
      );
    }
    if (_deck == null) {
      return _message(
        'Deck tidak ditemukan. Pilih deck lain di pengaturan gerbang.',
      );
    }
    if (_queue.isEmpty) {
      return _message('Deck ini belum punya kartu.');
    }
    final card = _current!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _buildHeader(palette),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: _progressValue,
            minHeight: 6,
            backgroundColor: palette.surface1,
          ),
        ),
        const SizedBox(height: 16),
        _buildCard(card, palette),
        const SizedBox(height: 12),
        Text(
          _fsrsMode
              ? 'Mode FSRS mengikuti pengaturan deck.'
              : 'Balik kartu lalu tandai hafal atau susah.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: palette.textMuted,
          ),
        ),
      ],
    );
  }

  double get _progressValue {
    if (_targetType == GateTargetType.cards) {
      if (_targetCards <= 0) return 0;
      return (_reviewed / _targetCards).clamp(0, 1).toDouble();
    }
    final targetSeconds = _targetMinutes * 60;
    if (targetSeconds <= 0) return 0;
    return (_elapsed.inSeconds / targetSeconds).clamp(0, 1).toDouble();
  }

  Widget _buildHeader(AppPalette palette) {
    final mode = _targetType == GateTargetType.cards
        ? '$_reviewed / $_targetCards kartu'
        : '${_formatDuration(_elapsed)} / $_targetMinutes menit';
    return Row(
      children: [
        Icon(Icons.lock_outline, size: 18, color: palette.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Selesaikan hafalan: $mode',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (_fsrsMode)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: palette.surface1,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'FSRS',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );

  Widget _buildCard(StudyCard card, AppPalette palette) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _isBack = !_isBack),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 260),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _isBack ? _buildBack(card, palette) : _buildFront(card, palette),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFront(StudyCard card, AppPalette palette) {
    return Column(
      key: const ValueKey('gate-front'),
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          card.front,
          textAlign: TextAlign.center,
          style: _jpStyle(
            card.category == CardCategory.kanji ? 72 : 44,
            palette,
            weight: FontWeight.w600,
          ),
        ),
        if (card.category == CardCategory.kotoba && card.reading.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            card.reading,
            textAlign: TextAlign.center,
            style: _jpStyle(
              22,
              palette,
              color: palette.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBack(StudyCard card, AppPalette palette) {
    final settings = widget.store.settings;
    return Column(
      key: const ValueKey('gate-back'),
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          card.front,
          textAlign: TextAlign.center,
          style: _jpStyle(36, palette, weight: FontWeight.w600),
        ),
        if (card.reading.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            card.reading,
            textAlign: TextAlign.center,
            style: _jpStyle(18, palette, color: palette.textSecondary),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          card.meaning,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
            height: 1.3,
          ),
        ),
        if (settings.showExamples && card.example.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            card.example,
            textAlign: TextAlign.center,
            style: _jpStyle(15, palette, color: palette.textSecondary),
          ),
        ],
      ],
    );
  }

  TextStyle _jpStyle(
    double size,
    AppPalette palette, {
    FontWeight? weight,
    Color? color,
  }) => TextStyle(
    fontSize: size,
    fontFamily: AppFonts.japanese,
    fontWeight: weight,
    color: color ?? palette.textPrimary,
    height: 1.25,
  );

  Widget _barContainer(Widget child) {
    final palette = AppPalette.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: palette.surface1,
          border: Border(top: BorderSide(color: palette.divider)),
        ),
        child: child,
      ),
    );
  }

  Widget _buildManualBar() {
    final card = _current!;
    final item = widget.store.progress[card.id];
    final difficult = item?.difficult ?? false;
    final memorized = item?.memorized ?? false;
    final palette = AppPalette.of(context);
    return _barContainer(
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: difficult
                    ? palette.warning
                    : palette.textPrimary,
                side: BorderSide(
                  color: difficult
                      ? palette.warning.withValues(alpha: 0.5)
                      : palette.borderSubtle,
                ),
              ),
              onPressed: () => _mark(difficult: !difficult, memorized: memorized ? false : null),
              child: Text(difficult ? 'Susah ✓' : 'Susah'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => _mark(memorized: !memorized, difficult: memorized ? null : false),
              child: Text(memorized ? 'Hafal ✓' : 'Sudah hafal'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFsrsBar() {
    final card = _current!;
    final palette = AppPalette.of(context);
    final colors = {
      ReviewRating.again: palette.danger,
      ReviewRating.hard: palette.warning,
      ReviewRating.good: palette.primary,
      ReviewRating.easy: palette.success,
    };
    return _barContainer(
      Row(
        children: [
          for (final rating in ReviewRating.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(58),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    foregroundColor: colors[rating],
                    side: BorderSide(
                      color: colors[rating]!.withValues(alpha: 0.5),
                    ),
                  ),
                  onPressed: () => _rate(rating),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        rating.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatInterval(
                          widget.store.previewDueFor(card, rating),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: colors[rating]!.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatInterval(DateTime due) {
    final diff = due.difference(_now().toUtc());
    if (diff.inMinutes < 60) return '${max(1, diff.inMinutes)} mnt';
    if (diff.inHours < 24) return '${diff.inHours} jam';
    return '${diff.inDays} hr';
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = max(0, duration.inSeconds);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
