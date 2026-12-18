import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_loading.dart';
import '../../data/services/blocker_bridge.dart';
import '../../domain/models/blocker_models.dart';

class BlockedAppPickerPage extends StatefulWidget {
  const BlockedAppPickerPage({
    required this.bridge,
    this.existing = const {},
    super.key,
  });

  final BlockerBridge bridge;
  final Set<String> existing;

  @override
  State<BlockedAppPickerPage> createState() => _BlockedAppPickerPageState();
}

class _BlockedAppPickerPageState extends State<BlockedAppPickerPage> {
  final TextEditingController _search = TextEditingController();
  List<InstalledApp> _apps = [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final apps = await widget.bridge
          .listLaunchableApps()
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is BlockerException
            ? error.toString()
            : error is TimeoutException
            ? 'Memuat aplikasi terlalu lama. Coba lagi.'
            : 'Gagal membaca daftar aplikasi yang terpasang.';
      });
    }
  }

  List<InstalledApp> get _filtered {
    final query = _query.trim().toLowerCase();
    return _apps.where((app) {
      if (widget.existing.contains(app.packageName)) return false;
      if (query.isEmpty) return true;
      return app.appLabel.toLowerCase().contains(query) ||
          app.packageName.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih aplikasi')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Cari aplikasi',
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? _buildSkeleton()
                : _error != null
                ? AppErrorState(
                    title: 'Gagal memuat aplikasi',
                    message: _error!,
                    onRetry: _load,
                  )
                : _filtered.isEmpty
                ? Center(
                    child: Text(
                      _apps.isEmpty
                          ? 'Tidak ada aplikasi yang bisa dipilih.'
                          : 'Semua aplikasi sudah ditambahkan.',
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _filtered.length,
                    itemBuilder: (context, index) {
                      final app = _filtered[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: EdgeInsets.zero,
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Text(_initial(app.appLabel)),
                            ),
                            title: Text(app.appLabel),
                            subtitle: Text(
                              app.packageName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => Navigator.pop(context, app),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) => const AppCard(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            SkeletonBox(width: 40, height: 40, radius: 20),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(widthFactor: 0.5, height: 14),
                  SizedBox(height: 8),
                  SkeletonBox(widthFactor: 0.8, height: 11),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _initial(String label) {
    final trimmed = label.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }
}
