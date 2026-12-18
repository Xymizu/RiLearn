import 'package:flutter/material.dart';

import '../theme/app_fonts.dart';
import '../theme/app_theme.dart';

class BrandedSplashScreen extends StatelessWidget {
  const BrandedSplashScreen({
    this.message = 'Menyiapkan aplikasi...',
    this.subtitle,
    super.key,
  });

  final String message;
  final String? subtitle;

  static const background = Color(0xFF0E0E12);

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x330A6CFF),
                        blurRadius: 36,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: Image.asset(
                      'assets/logo/rilearn_logo.png',
                      width: 112,
                      height: 112,
                      filterQuality: FilterQuality.high,
                      semanticLabel: 'Logo RiLearn',
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'RiLearn',
                  style: const TextStyle(
                    fontFamily: AppFonts.latin,
                    fontSize: 28,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: Colors.white,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: AppFonts.latin,
                      fontSize: 14,
                      height: 1.4,
                      color: Color(0xFF9A9EA7),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                SizedBox(
                  width: 132,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: const LinearProgressIndicator(
                      minHeight: 3,
                      backgroundColor: Color(0xFF23262B),
                      color: Color(0xFF0A6CFF),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppFonts.latin,
                    fontSize: 12,
                    height: 1.4,
                    color: Color(0xFF9A9EA7),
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

class AppErrorState extends StatelessWidget {
  const AppErrorState({
    required this.message,
    this.title = 'Terjadi kendala',
    this.onRetry,
    this.retryLabel = 'Coba lagi',
    this.secondaryLabel,
    this.onSecondary,
    super.key,
  });

  final String message;
  final String title;
  final VoidCallback? onRetry;
  final String retryLabel;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasSecondary = secondaryLabel != null && onSecondary != null;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: palette.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Icon(
                  Icons.cloud_off_rounded,
                  size: 30,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onRetry,
                    child: Text(retryLabel),
                  ),
                ),
              ],
              if (hasSecondary) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onSecondary,
                    child: Text(secondaryLabel!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    this.width,
    this.height = 14,
    this.radius = 8,
    this.widthFactor,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;
  final double? widthFactor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: palette.surface2,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: palette.borderSubtle),
      ),
    );
    if (widthFactor == null) return box;
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: box,
    );
  }
}
