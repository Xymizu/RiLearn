import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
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
    final apps = await widget.bridge.listLaunchableApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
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
                ? const Center(child: CircularProgressIndicator())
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

  String _initial(String label) {
    final trimmed = label.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }
}
