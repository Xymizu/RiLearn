import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../data/repositories/study_store.dart';
import '../../data/services/blocker_bridge.dart';
import '../../domain/models/blocker_models.dart';
import '../../domain/models/card_models.dart';
import 'blocked_app_picker_page.dart';

class BlockerSettingsPage extends StatefulWidget {
  const BlockerSettingsPage({super.key});

  @override
  State<BlockerSettingsPage> createState() => _BlockerSettingsPageState();
}

class _BlockerSettingsPageState extends State<BlockerSettingsPage>
    with WidgetsBindingObserver {
  BlockerStatus? _status;
  List<BlockedAppConfig> _apps = [];
  bool _loading = true;
  bool _saving = false;

  StudyStore get _store => context.read<StudyStore>();
  BlockerBridge get _bridge => context.read<BlockerBridge>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _load() async {
    final status = await _bridge.status();
    final apps = await _bridge.getBlockedApps();
    if (!mounted) return;
    setState(() {
      _status = status;
      _apps = apps;
      _loading = false;
    });
  }

  Future<void> _refreshStatus() async {
    final status = await _bridge.status();
    if (!mounted) return;
    setState(() => _status = status);
  }

  Future<void> _saveApps() async {
    setState(() => _saving = true);
    await _bridge.setBlockedApps(_apps);
    if (_apps.any((app) => app.enabled) &&
        !(_status?.blockerEnabled ?? false)) {
      await _bridge.setEnabled(true);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    await _load();
  }

  Future<void> _toggleEnabled(bool value) async {
    setState(() {
      final current = _status!;
      _status = BlockerStatus(
        supported: current.supported,
        blockerEnabled: value,
        accessibilityEnabled: current.accessibilityEnabled,
        batteryOptimized: current.batteryOptimized,
        pendingDeltaCount: current.pendingDeltaCount,
        overlayGranted: current.overlayGranted,
      );
    });
    await _bridge.setEnabled(value);
    await _refreshStatus();
  }

  Future<void> _toggleApp(BlockedAppConfig app, bool value) async {
    setState(() {
      _apps = [
        for (final item in _apps)
          if (item.packageName == app.packageName)
            item.copyWith(enabled: value)
          else
            item,
      ];
    });
    await _saveApps();
  }

  Future<void> _addApp() async {
    final existing = _apps.map((app) => app.packageName).toSet();
    final selected = await Navigator.push<InstalledApp>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            BlockedAppPickerPage(bridge: _bridge, existing: existing),
      ),
    );
    if (selected == null || !mounted) return;
    final decks = _store.visibleDecks;
    if (decks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada deck untuk dipakai.')),
      );
      return;
    }
    final result = await _showEditor(
      BlockedAppConfig(
        packageName: selected.packageName,
        appLabel: selected.appLabel,
        deckId: decks.first.id,
      ),
      isNew: true,
    );
    if (result?.config == null || !mounted) return;
    setState(() => _apps = [..._apps, result!.config!]);
    await _saveApps();
  }

  Future<void> _editApp(BlockedAppConfig app) async {
    final result = await _showEditor(app, isNew: false);
    if (result == null || !mounted) return;
    if (result.deleted) {
      setState(() {
        _apps = _apps
            .where((item) => item.packageName != app.packageName)
            .toList();
      });
      await _saveApps();
      return;
    }
    final config = result.config;
    if (config == null) return;
    setState(() {
      _apps = [
        for (final item in _apps)
          if (item.packageName == app.packageName) config else item,
      ];
    });
    await _saveApps();
  }

  Future<_EditorResult?> _showEditor(
    BlockedAppConfig app, {
    required bool isNew,
  }) {
    return showModalBottomSheet<_EditorResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) =>
          _BlockedAppEditor(decks: _store.visibleDecks, app: app, isNew: isNew),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(title: const Text('Gerbang Hafalan')),
      body: _loading || status == null
          ? const Center(child: CircularProgressIndicator())
          : !status.supported
          ? _buildUnsupported()
          : Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (!status.blockerEnabled) ...[
                      _buildInactiveBanner(),
                      const SizedBox(height: 12),
                    ],
                    _buildPermissions(status),
                    const SizedBox(height: 12),
                    _buildMasterSwitch(status),
                    const SizedBox(height: 12),
                    _buildAppsSection(),
                    const SizedBox(height: 12),
                    _buildInfoCard(),
                  ],
                ),
                if (_saving)
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
              ],
            ),
    );
  }

  Widget _buildUnsupported() {
    final palette = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Gerbang Hafalan hanya tersedia di Android. Fitur ini memakai '
            'layanan aksesibilitas untuk mendeteksi aplikasi yang dibuka.',
            style: TextStyle(color: palette.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildInactiveBanner() {
    final palette = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: palette.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gerbang belum aktif',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Selama gerbang nonaktif, aplikasi yang ditambahkan tidak akan '
            'dikunci. Aktifkan master switch di bawah.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => _toggleEnabled(true),
            child: const Text('Aktifkan sekarang'),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissions(BlockerStatus status) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: palette.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Izin yang dibutuhkan',
                    style: textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          _permissionTile(
            ok: status.accessibilityEnabled,
            icon: Icons.accessibility_new,
            title: 'Layanan aksesibilitas',
            subtitle: status.accessibilityEnabled
                ? 'Aktif. Gerbang bisa mendeteksi aplikasi yang dibuka.'
                : 'Belum aktif. Tanpa izin ini gerbang tidak berjalan.',
            actionLabel: 'Buka',
            onAction: _bridge.openAccessibilitySettings,
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _permissionTile(
            ok: status.overlayGranted,
            icon: Icons.layers_outlined,
            title: 'Tampil di atas aplikasi lain',
            subtitle: status.overlayGranted
                ? 'Aktif. Gerbang tampil sebagai overlay di atas aplikasi.'
                : 'Opsional. Gerbang utama memakai overlay aksesibilitas; izin ini '
                      'membantu di Xiaomi/HyperOS.',
            actionLabel: 'Buka',
            onAction: _bridge.openOverlaySettings,
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _permissionTile(
            ok: !status.batteryOptimized,
            icon: Icons.battery_saver,
            title: 'Baterai tanpa batas',
            subtitle: status.batteryOptimized
                ? 'Disarankan agar layanan tidak dimatikan sistem.'
                : 'Sudah dikecualikan dari optimasi baterai.',
            actionLabel: 'Atur',
            onAction: _bridge.openBatteryOptimizationSettings,
          ),
        ],
      ),
    );
  }

  Widget _permissionTile({
    required bool ok,
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required Future<void> Function() onAction,
  }) {
    final palette = AppPalette.of(context);
    return ListTile(
      leading: Icon(icon, color: ok ? palette.success : palette.warning),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: TextButton(
        onPressed: () => onAction(),
        child: Text(actionLabel),
      ),
    );
  }

  Widget _buildMasterSwitch(BlockerStatus status) {
    final palette = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SwitchListTile(
        title: const Text('Aktifkan gerbang hafalan'),
        subtitle: Text(
          status.blockerEnabled
              ? 'Aktif. Aplikasi terjaga akan menampilkan hafalan saat dibuka.'
              : 'Nonaktif. Master switch ini wajib ON agar gerbang berjalan.',
          style: TextStyle(color: palette.textSecondary, fontSize: 12),
        ),
        value: status.blockerEnabled,
        onChanged: _toggleEnabled,
      ),
    );
  }

  Widget _buildAppsSection() {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Aplikasi terjaga', style: textTheme.titleMedium),
            ),
            Text(
              '${_apps.length}',
              style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_apps.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Belum ada aplikasi terjaga. Tambahkan aplikasi yang ingin '
              'dikunci dengan hafalan.',
              style: TextStyle(color: palette.textSecondary),
            ),
          )
        else
          for (final app in _apps) ...[
            _buildAppTile(app),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _addApp,
            icon: const Icon(Icons.add),
            label: const Text('Tambah aplikasi'),
          ),
        ),
      ],
    );
  }

  Widget _buildAppTile(BlockedAppConfig app) {
    final deck = _store.deckById(app.deckId);
    final mode = _store.schedulerModeFor(app.deckId) == SchedulerMode.fsrs
        ? 'FSRS'
        : 'Normal';
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: CircleAvatar(child: Text(_initial(app.appLabel))),
        title: Text(app.appLabel),
        subtitle: Text(
          '${deck?.name ?? app.deckId} · $mode\n'
          'Target ${app.targetLabel} · akses ${app.graceMinutes} menit',
        ),
        isThreeLine: true,
        trailing: Switch(
          value: app.enabled,
          onChanged: (value) => _toggleApp(app, value),
        ),
        onTap: () => _editApp(app),
      ),
    );
  }

  Widget _buildInfoCard() {
    final palette = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: palette.textMuted),
              const SizedBox(width: 8),
              Text('Cara kerja', style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Saat aplikasi terjaga dibuka, RiLearn menampilkan gerbang hafalan '
            'sebagai overlay di atas aplikasi tanpa berpindah ke aplikasi lain. '
            'Setelah target kartu atau durasi tercapai, aplikasi bisa dipakai '
            'selama waktu akses yang diatur. Progres hafalan tetap tercatat ke '
            'deck.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            'Khusus Xiaomi/HyperOS: aktifkan Autostart, pilih penghemat baterai '
            '"Tanpa batasan" (No restrictions), dan kunci aplikasi di menu Recents '
            'agar layanan tidak dimatikan sistem.',
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _bridge.openAppDetails,
              icon: const Icon(Icons.phone_android, size: 18),
              label: const Text('Buka info aplikasi (Autostart/izin)'),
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

class _EditorResult {
  const _EditorResult.save(this.config) : deleted = false;
  const _EditorResult.delete() : config = null, deleted = true;

  final BlockedAppConfig? config;
  final bool deleted;
}

class _BlockedAppEditor extends StatefulWidget {
  const _BlockedAppEditor({
    required this.decks,
    required this.app,
    required this.isNew,
  });

  final List<StudyDeck> decks;
  final BlockedAppConfig app;
  final bool isNew;

  @override
  State<_BlockedAppEditor> createState() => _BlockedAppEditorState();
}

class _BlockedAppEditorState extends State<_BlockedAppEditor> {
  late String _deckId = widget.app.deckId;
  late GateTargetType _targetType = widget.app.targetType;
  late int _targetCards = widget.app.targetCards;
  late int _targetMinutes = widget.app.targetMinutes;
  late int _graceMinutes = widget.app.graceMinutes;
  late bool _enabled = widget.app.enabled;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final deckIds = widget.decks.map((deck) => deck.id).toList();
    final deckItems = [
      for (final deck in widget.decks)
        DropdownMenuItem(value: deck.id, child: Text(deck.name)),
      if (!deckIds.contains(_deckId))
        DropdownMenuItem(
          value: _deckId,
          child: Text(_deckId.isEmpty ? 'Pilih deck' : _deckId),
        ),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(child: Text(_initial(widget.app.appLabel))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.app.appLabel, style: textTheme.titleMedium),
                    Text(
                      widget.app.packageName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _deckId.isEmpty ? null : _deckId,
            decoration: const InputDecoration(labelText: 'Deck hafalan'),
            items: deckItems,
            onChanged: (value) => setState(() => _deckId = value ?? _deckId),
          ),
          const SizedBox(height: 12),
          Text('Target lulus', style: textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<GateTargetType>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: GateTargetType.cards,
                icon: Icon(Icons.style_outlined),
                label: Text('Jumlah kartu'),
              ),
              ButtonSegment(
                value: GateTargetType.minutes,
                icon: Icon(Icons.timer_outlined),
                label: Text('Durasi'),
              ),
            ],
            selected: {_targetType},
            onSelectionChanged: (selection) =>
                setState(() => _targetType = selection.first),
          ),
          const SizedBox(height: 12),
          if (_targetType == GateTargetType.cards)
            DropdownButtonFormField<int>(
              initialValue: _targetCards,
              decoration: const InputDecoration(labelText: 'Jumlah kartu'),
              items: [
                for (final value in _intOptions(_targetCards, const [
                  5,
                  10,
                  15,
                  20,
                  30,
                  50,
                ]))
                  DropdownMenuItem(value: value, child: Text('$value kartu')),
              ],
              onChanged: (value) =>
                  setState(() => _targetCards = value ?? _targetCards),
            )
          else
            DropdownButtonFormField<int>(
              initialValue: _targetMinutes,
              decoration: const InputDecoration(labelText: 'Durasi hafalan'),
              items: [
                for (final value in _intOptions(_targetMinutes, const [
                  1,
                  2,
                  3,
                  5,
                  10,
                  15,
                  30,
                ]))
                  DropdownMenuItem(value: value, child: Text('$value menit')),
              ],
              onChanged: (value) =>
                  setState(() => _targetMinutes = value ?? _targetMinutes),
            ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _graceMinutes,
            decoration: const InputDecoration(labelText: 'Akses setelah lulus'),
            items: [
              for (final value in _intOptions(_graceMinutes, const [
                1,
                5,
                10,
                15,
                30,
                60,
              ]))
                DropdownMenuItem(value: value, child: Text('$value menit')),
            ],
            onChanged: (value) =>
                setState(() => _graceMinutes = value ?? _graceMinutes),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktifkan untuk aplikasi ini'),
            value: _enabled,
            onChanged: (value) => setState(() => _enabled = value),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (!widget.isNew)
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, const _EditorResult.delete()),
                  style: TextButton.styleFrom(foregroundColor: palette.danger),
                  child: const Text('Hapus'),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _deckId.isEmpty ? null : _save,
                child: const Text('Simpan'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _save() {
    Navigator.pop(
      context,
      _EditorResult.save(
        widget.app.copyWith(
          deckId: _deckId,
          targetType: _targetType,
          targetCards: _targetCards,
          targetMinutes: _targetMinutes,
          graceMinutes: _graceMinutes,
          enabled: _enabled,
        ),
      ),
    );
  }

  List<int> _intOptions(int current, List<int> base) {
    final values = {...base, current}.toList()..sort();
    return values;
  }

  String _initial(String label) {
    final trimmed = label.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }
}
