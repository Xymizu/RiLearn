import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/navigation/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({required this.onCompleted, super.key});
  final ValueChanged<String> onCompleted;
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _stepCount = 3;
  final _controller = TextEditingController();
  int _step = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _name => _controller.text.trim();

  bool get _canContinue =>
      _step != 1 || (_name.isNotEmpty && _name.length <= 20);

  void _finish() {
    final name = _name;
    if (name.isEmpty || name.length > 20) return;
    FocusScope.of(context).unfocus();
    widget.onCompleted(name);
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.dashboard,
      arguments: name,
    );
  }

  void _next() {
    if (!_canContinue) return;
    if (_step >= _stepCount - 1) {
      _finish();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step++);
  }

  void _back() {
    if (_step == 0) return;
    FocusScope.of(context).unfocus();
    setState(() => _step--);
  }

  Future<void> _openBlockerSettings() async {
    FocusScope.of(context).unfocus();
    await Navigator.pushNamed(context, AppRoutes.blocker);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: _step > 0
                        ? IconButton(
                            tooltip: 'Kembali',
                            onPressed: _back,
                            icon: const Icon(Icons.arrow_back_rounded),
                          )
                        : null,
                  ),
                  Expanded(
                    child: _StepProgress(current: _step, total: _stepCount),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    0 => _buildWelcome(context),
                    1 => _buildNameForm(context),
                    _ => _buildBlockerStep(context),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcome(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 48),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x260A6CFF),
                        blurRadius: 32,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: Image.asset(
                      'assets/logo/rilearn_logo.png',
                      width: 136,
                      height: 136,
                      filterQuality: FilterQuality.high,
                      semanticLabel: 'Logo RiLearn',
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'RiLearn',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineLarge?.copyWith(fontSize: 34),
                ),
                const SizedBox(height: 10),
                Text(
                  'Belajar bahasa Jepang dengan ritme yang pas untukmu.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 28),
                AppCard(
                  child: Column(
                    children: const [
                      _ValueRow(
                        icon: Icons.style_outlined,
                        text: 'Kartu kosakata dan kanji N5 sampai N3',
                      ),
                      SizedBox(height: 14),
                      _ValueRow(
                        icon: Icons.track_changes_rounded,
                        text: 'Target harian dan progres yang mudah dipantau',
                      ),
                      SizedBox(height: 14),
                      _ValueRow(
                        icon: Icons.shield_outlined,
                        text: 'Gerbang Hafalan untuk menjaga fokus belajar',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                PrimaryButton(onPressed: _next, label: 'Lanjut'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNameForm(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 48),
          ),
          child: Center(
            child: AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Siapa nama panggilanmu?',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nama ini akan muncul di dashboard.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _controller,
                    maxLength: 20,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _next(),
                    decoration: const InputDecoration(
                      labelText: 'Nama panggilan',
                      hintText: 'Contoh: Fahri',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 4),
                  PrimaryButton(
                    onPressed: _canContinue ? _next : null,
                    label: 'Lanjut',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBlockerStep(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 48),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    child: Icon(
                      Icons.shield_outlined,
                      size: 34,
                      color: palette.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Gerbang Hafalan (opsional)',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Pilih aplikasi yang sering mengganggu belajar. Sebelum '
                  'membukanya, kamu perlu menghafal beberapa kartu terlebih '
                  'dahulu.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                AppCard(
                  child: Column(
                    children: const [
                      _ValueRow(
                        icon: Icons.apps_rounded,
                        text: 'Pilih aplikasi sendiri',
                      ),
                      SizedBox(height: 14),
                      _ValueRow(
                        icon: Icons.menu_book_outlined,
                        text: 'Tentukan deck dan target hafalan',
                      ),
                      SizedBox(height: 14),
                      _ValueRow(
                        icon: Icons.tune_rounded,
                        text: 'Bisa diubah kapan saja di Pengaturan',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                PrimaryButton(onPressed: _finish, label: 'Mulai belajar'),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openBlockerSettings,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Atur Gerbang (opsional)'),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Kamu bisa melewati langkah ini dan mengaturnya nanti.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      label: 'Langkah ${current + 1} dari $total',
      child: Row(
        children: [
          for (var index = 0; index < total; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                height: 4,
                decoration: BoxDecoration(
                  color: index <= current
                      ? palette.primary
                      : palette.surface3,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: palette.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: palette.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodyMedium?.copyWith(
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
