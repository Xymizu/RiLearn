import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/navigation/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'data/repositories/onboarding_repository.dart';
import 'data/repositories/study_store.dart';
import 'data/services/blocker_bridge.dart';
import 'domain/models/card_models.dart' as models;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BootstrapApp());
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  StudyStore? _store;
  final MethodChannelBlockerBridge _blockerBridge =
      MethodChannelBlockerBridge();

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final store = StudyStore();
    await store.load();
    try {
      final deltas = await _blockerBridge.takePendingDeltas();
      if (deltas.isNotEmpty) {
        await store.applyGateDeltas(deltas);
      }
    } catch (_) {
      // Gerbang hanya tersedia di Android; abaikan bila channel tidak ada.
    }
    if (!mounted) return;
    setState(() => _store = store);
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    if (store != null) {
      return MyApp(store: store, blockerBridge: _blockerBridge);
    }
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'RiLearn',
      home: Scaffold(backgroundColor: Colors.black, body: SizedBox.expand()),
    );
  }
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.onboardingRepository,
    this.store,
    this.blockerBridge,
  });

  final OnboardingRepository? onboardingRepository;
  final StudyStore? store;
  final BlockerBridge? blockerBridge;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final OnboardingRepository _onboardingRepository =
      widget.onboardingRepository ?? InMemoryOnboardingRepository();
  late final StudyStore _store = widget.store ?? StudyStore();
  late final BlockerBridge _blockerBridge =
      widget.blockerBridge ?? MethodChannelBlockerBridge();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_store.flushSave());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_applyPendingDeltas());
    }
  }

  Future<void> _applyPendingDeltas() async {
    try {
      final deltas = await _blockerBridge.takePendingDeltas();
      if (deltas.isEmpty) return;
      await _store.applyGateDeltas(deltas);
    } catch (_) {
      // Abaikan bila fitur gerbang tidak tersedia di platform ini.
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
        Provider<BlockerBridge>.value(value: _blockerBridge),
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
