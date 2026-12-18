import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/app_loading.dart';
import 'data/repositories/study_store.dart';
import 'data/services/blocker_bridge.dart';
import 'domain/models/blocker_models.dart';
import 'presentation/pages/gate_page.dart';

@pragma('vm:entry-point')
void gateMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GateBootstrap());
}

class GateBootstrap extends StatefulWidget {
  const GateBootstrap({
    super.key,
    this.bridge,
    this.storeLoader,
    this.startupTimeout = const Duration(seconds: 12),
    this.idleConfigTimeout = const Duration(seconds: 3),
  });

  final GateBridge? bridge;
  final Future<StudyStore> Function()? storeLoader;
  final Duration startupTimeout;
  final Duration idleConfigTimeout;

  @override
  State<GateBootstrap> createState() => _GateBootstrapState();
}

class _GateBootstrapState extends State<GateBootstrap> {
  late final GateBridge _bridge = widget.bridge ?? MethodChannelGateBridge();
  MethodChannelGateBridge? get _sessionBridge =>
      _bridge is MethodChannelGateBridge ? _bridge : null;

  StudyStore? _store;
  GateLaunchConfig? _config;
  GateLaunchConfig? _pendingConfig;
  String? _error;
  int _sessionKey = 0;
  int _generation = 0;
  Timer? _configWaitTimer;

  @override
  void initState() {
    super.initState();
    _sessionBridge?.setSessionHandler(_onNativeCall);
    unawaited(_start());
  }

  @override
  void dispose() {
    _configWaitTimer?.cancel();
    _sessionBridge?.setSessionHandler(null);
    super.dispose();
  }

  Future<dynamic> _onNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'openGate':
        final raw = call.arguments;
        if (raw is Map) {
          _receiveSession(GateLaunchConfig.fromMap(raw));
          return true;
        }
        return false;
      case 'closeGate':
        _endSession();
        return true;
      default:
        throw MissingPluginException('Metode ${call.method} tidak dikenal.');
    }
  }

  Future<StudyStore> _defaultStoreLoader() async {
    final store = StudyStore();
    await store.load();
    return store;
  }

  Future<(GateLaunchConfig?, Object?)> _readInitialConfig() async {
    try {
      return (await _bridge.config(), null);
    } catch (error) {
      return (null, error);
    }
  }

  Future<void> _start() async {
    final generation = ++_generation;
    _configWaitTimer?.cancel();
    _configWaitTimer = null;
    final configFuture = _readInitialConfig();
    try {
      final loader = widget.storeLoader ?? _defaultStoreLoader;
      final store = await loader().timeout(widget.startupTimeout);
      if (!mounted || generation != _generation) return;
      setState(() => _store = store);
      final pending = _pendingConfig ?? _config;
      if (pending != null) {
        _activateSession(pending);
        return;
      }
      final (config, configError) = await configFuture.timeout(
        widget.startupTimeout,
      );
      if (!mounted || generation != _generation) return;
      if (_pendingConfig != null || _config != null) return;
      if (configError != null) {
        setState(() => _error = _describeError(configError));
        return;
      }
      if (config != null) {
        _activateSession(config);
        return;
      }
      _scheduleConfigWait(generation);
    } on TimeoutException {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = 'Gerbang terlalu lama dimuat. Periksa koneksi lalu coba lagi.';
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = _describeError(error));
    }
  }

  void _scheduleConfigWait(int generation) {
    _configWaitTimer?.cancel();
    _configWaitTimer = Timer(widget.idleConfigTimeout, () {
      if (!mounted || generation != _generation) return;
      if (_config != null || _pendingConfig != null) return;
      setState(() => _error = 'Konfigurasi gerbang tidak ditemukan.');
    });
  }

  void _receiveSession(GateLaunchConfig config) {
    _pendingConfig = config;
    if (!mounted) return;
    if (_store == null) return;
    if (_config?.packageName == config.packageName) return;
    _activateSession(config);
  }

  void _activateSession(GateLaunchConfig config) {
    if (!mounted || _store == null) return;
    _configWaitTimer?.cancel();
    _configWaitTimer = null;
    _pendingConfig = null;
    setState(() {
      _config = config;
      _error = null;
      _sessionKey++;
    });
  }

  void _endSession() {
    _configWaitTimer?.cancel();
    _configWaitTimer = null;
    _pendingConfig = null;
    if (!mounted) {
      _config = null;
      return;
    }
    if (_config != null) {
      setState(() => _config = null);
    }
  }

  Future<void> _notifySessionShown() async {
    try {
      await _sessionBridge?.notifySessionShown();
    } catch (_) {
      // Fallback native tetap berjalan jika ack gagal dikirim.
    }
  }

  Future<void> _retry() async {
    _configWaitTimer?.cancel();
    _configWaitTimer = null;
    setState(() {
      _store = null;
      _config = null;
      _pendingConfig = null;
      _error = null;
    });
    await _start();
  }

  Future<void> _giveUp() async {
    try {
      await _bridge.giveUp();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Gagal menutup gerbang. ${_describeError(error)}');
    }
  }

  String _describeError(Object error) {
    if (error is BlockerException) return error.toString();
    if (error is TimeoutException) {
      return 'Gerbang terlalu lama dimuat. Periksa koneksi lalu coba lagi.';
    }
    return 'Gagal memuat gerbang: $error';
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    final store = _store;
    final error = _error;

    final Widget home;
    if (config != null && store != null) {
      home = ChangeNotifierProvider<StudyStore>.value(
        value: store,
        child: GatePage(
          key: ValueKey(_sessionKey),
          config: config,
          bridge: _bridge,
          onReady: _notifySessionShown,
        ),
      );
    } else if (error != null) {
      home = Scaffold(
        appBar: AppBar(title: const Text('Gerbang Hafalan')),
        body: AppErrorState(
          title: 'Gerbang tidak bisa dibuka',
          message: error,
          onRetry: _retry,
          secondaryLabel: 'Kembali',
          onSecondary: _giveUp,
        ),
      );
    } else {
      home = const BrandedSplashScreen(
        subtitle: 'Gerbang Hafalan',
        message: 'Menyiapkan gerbang hafalan...',
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Gerbang Hafalan',
      theme: AppTheme.dark(),
      home: home,
    );
  }
}
