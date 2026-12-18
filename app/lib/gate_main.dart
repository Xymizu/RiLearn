import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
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
  const GateBootstrap({super.key});

  @override
  State<GateBootstrap> createState() => _GateBootstrapState();
}

class _GateBootstrapState extends State<GateBootstrap> {
  final MethodChannelGateBridge _bridge = MethodChannelGateBridge();
  StudyStore? _store;
  GateLaunchConfig? _config;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await _bridge.config();
      if (config == null) {
        if (mounted) {
          setState(() {
            _error = 'Konfigurasi gerbang tidak ditemukan.';
          });
        }
        return;
      }
      final store = StudyStore();
      await store.load();
      if (!mounted) return;
      setState(() {
        _store = store;
        _config = config;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat gerbang: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    final store = _store;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Gerbang Hafalan',
      theme: AppTheme.dark(),
      home: config == null || store == null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: () => _bridge.giveUp(),
                              child: const Text('Kembali'),
                            ),
                          ],
                        ),
                ),
              ),
            )
          : ChangeNotifierProvider<StudyStore>.value(
              value: store,
              child: GatePage(config: config, bridge: _bridge),
            ),
    );
  }
}
