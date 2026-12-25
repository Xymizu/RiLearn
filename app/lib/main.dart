import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/navigation/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/widgets/app_loading.dart';
import 'data/repositories/onboarding_repository.dart';
import 'data/repositories/study_store.dart';
import 'domain/models/card_models.dart' as models;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BootstrapApp());
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({
    super.key,
    this.storeLoader,
    this.bootstrapTimeout = const Duration(seconds: 10),
  });

  final Future<StudyStore> Function()? storeLoader;
  final Duration bootstrapTimeout;

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  StudyStore? _store;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<StudyStore> _defaultStoreLoader() async {
    final store = StudyStore();
    await store.load();
    return store;
  }

  String _describeError(Object error) {
    if (error is TimeoutException) {
      return 'Memuat data terlalu lama. Periksa perangkat lalu coba lagi.';
    }
    return 'Data belajar gagal dimuat. Coba lagi beberapa saat lagi.';
  }

  Future<void> _bootstrap() async {
    final generation = ++_generation;
    try {
      final loader = widget.storeLoader ?? _defaultStoreLoader;
      final store = await loader().timeout(widget.bootstrapTimeout);
      if (!mounted || generation != _generation) return;
      setState(() {
        _store = store;
        _error = null;
      });
    } catch (error, stackTrace) {
      debugPrint('Bootstrap gagal: $error\n$stackTrace');
      if (!mounted || generation != _generation) return;
      setState(() {
        _store = null;
        _error = _describeError(error);
      });
    }
  }

  void _retry() {
    setState(() {
      _store = null;
      _error = null;
    });
    _bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final Widget child;
    if (store != null) {
      child = MyApp(
        key: const ValueKey('rilearn-main'),
        store: store,
      );
    } else {
      child = MaterialApp(
        key: const ValueKey('rilearn-bootstrap'),
        debugShowCheckedModeBanner: false,
        title: 'RiLearn',
        theme: AppTheme.dark(),
        home: Scaffold(
          backgroundColor: BrandedSplashScreen.background,
          body: _error != null
              ? AppErrorState(
                  title: 'Gagal memuat data',
                  message: _error!,
                  onRetry: _retry,
                )
              : const BrandedSplashScreen(
                  message: 'Menyiapkan data belajar...',
                ),
        ),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        alignment: Alignment.topLeft,
        textDirection: TextDirection.ltr,
        children: [...previousChildren, ?currentChild],
      ),
      child: child,
    );
  }
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.onboardingRepository,
    this.store,
  });

  final OnboardingRepository? onboardingRepository;
  final StudyStore? store;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final OnboardingRepository _onboardingRepository =
      widget.onboardingRepository ?? InMemoryOnboardingRepository();
  late final StudyStore _store = widget.store ?? StudyStore();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_store.flushSave());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<StudyStore>.value(value: _store),
        ChangeNotifierProvider<ThemeController>(
          create: (_) => ThemeController(
            mode: _store.settings.theme == models.AppTheme.dark
                ? ThemeMode.dark
                : ThemeMode.light,
          ),
        ),
        Provider<OnboardingRepository>.value(value: _onboardingRepository),
      ],
      child: Builder(
        builder: (context) {
          final themeController = context.watch<ThemeController>();
          return MaterialApp(
            title: 'RiLearn',
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.mode,
            themeAnimationDuration: const Duration(milliseconds: 250),
            themeAnimationCurve: Curves.easeOutCubic,
            initialRoute:
                _onboardingRepository.isCompleted ||
                    _store.settings.nickname != null
                ? AppRoutes.dashboard
                : AppRoutes.onboarding,
            onGenerateRoute: (settings) => AppRouter.onGenerateRoute(settings),
          );
        },
      ),
    );
  }
}
