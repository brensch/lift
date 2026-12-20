import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../logic/exercises.dart' show unsortedLifts;
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/account_sync.dart';
import '../services/error_modal_service.dart';
import '../services/file_saver.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/dialogs/confirm_dialog.dart';
import '../widgets/common/flat.dart';
import 'other_app_import_screen.dart';

/// Import/Export: take a copy of the account (the export, gzipped, saved
/// where the person picks), or bring a file in: this account's export, or
/// another app's. Each says what it's doing while it does it.
/// Schlift's icon, in the line saying to pick Schlift from another app.
const _appIcon = AssetImage('assets/brand/app_icon.png');

/// Reads the page's icon into the image cache, so the page opens with it
/// there rather than popping it in a moment later. Done before it opens.
Future<void> precacheYourData(BuildContext context) =>
    precacheImage(_appIcon, context);

class YourDataScreen extends StatefulWidget {
  const YourDataScreen({super.key});

  @override
  State<YourDataScreen> createState() => _YourDataScreenState();
}

class _YourDataScreenState extends State<YourDataScreen> {
  bool _exporting = false;
  bool _importing = false;

  /// What the last export or import came to, under its row.
  String? _exportDone;
  String? _importDone;

  bool get _busy => _exporting || _importing;

  /// Say what the export is, then make it and save it where the person
  /// picks.
  Future<void> _export() async {
    final sync = context.read<AccountSync>();
    final name = context.read<AuthProvider>().username ?? '';
    final c = copy.yourData;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(c.exportAbout),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(c.exportGo),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() {
      _exporting = true;
      _exportDone = null;
    });
    try {
      final file = await sync.export(name);
      final size = _megabytes(await file.length());
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportDone = c.exported.replaceAll('{size}', size);
      });
      final saved = await FileSaver.saveAs(file, file.uri.pathSegments.last);
      if (saved && mounted) {
        setState(() => _exportDone = c.saved.replaceAll('{size}', size));
      }
    } catch (e) {
      if (mounted) setState(() => _exporting = false);
      ErrorModalService.showError(
        c.exportFailed.replaceAll('{error}', sayError(e)),
      );
    }
  }

  /// Pick a file: this account's export comes back in here; any other
  /// app's (a CSV) goes to its own page to be looked over first.
  Future<void> _import() async {
    final sync = context.read<AccountSync>();
    final workouts = context.read<WorkoutProvider>();
    final settings = context.read<SettingsProvider>();
    final userId = context.read<AuthProvider>().userId;
    final c = copy.yourData;
    if (userId == null) return;
    // A document picker only: no photo library, so no purpose string.
    final file = await openFile();
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (!_isExport(bytes)) {
      final String csv;
      try {
        csv = utf8.decode(bytes);
      } on FormatException {
        ErrorModalService.showError(copy.appImport.notText);
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => OtherAppImportScreen(csv: csv)),
      );
      return;
    }
    final path = file.path;
    setState(() {
      _importing = true;
      _importDone = null;
    });
    try {
      final whose = await sync.importFile(path, addOther: _addOther);
      if (whose == null) {
        if (mounted) setState(() => _importing = false);
        return;
      }
      await settings.load();
      await workouts.loadActiveWorkout(userId);
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importDone = c.imported;
      });
    } catch (e) {
      if (mounted) setState(() => _importing = false);
      ErrorModalService.showError(
        c.importFailed.replaceAll('{error}', sayError(e)),
      );
    }
  }

  /// Whether to add the training of the account called [name], whose file
  /// was picked while signed in to this one.
  Future<bool> _addOther(String name) async {
    if (!mounted) return false;
    final c = copy.yourData;
    return confirmDialog(
      context,
      title: name.isEmpty
          ? c.otherTitleNoName
          : c.otherTitle.replaceAll('{name}', name),
      body: c.otherBody,
      confirm: c.otherAdd,
      cancel: c.otherCancel,
    );
  }

  /// An export is SQLite, gzipped (as made) or not (once unzipped): it
  /// starts with gzip's two bytes, or SQLite's header ("SQLite format 3").
  static bool _isExport(List<int> bytes) {
    const gzip = [0x1f, 0x8b];
    const sqlite = [
      0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66, //
      0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33,
    ];
    bool startsWith(List<int> head) =>
        bytes.length >= head.length &&
        Iterable<int>.generate(head.length).every((i) => bytes[i] == head[i]);
    return startsWith(gzip) || startsWith(sqlite);
  }

  static String _megabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    // The Sort row comes and goes with the lifts waiting.
    context.watch<WorkoutProvider>();
    final c = copy.yourData;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _Action(
            icon: AppIcons.upload,
            label: c.exportButton,
            status: _exporting ? c.exporting : _exportDone,
            working: _exporting,
            onTap: _busy ? null : _export,
          ),
          _Action(
            icon: AppIcons.download,
            label: c.importButton,
            status: _importing ? c.importing : _importDone,
            working: _importing,
            onTap: _busy ? null : _import,
          ),
          if (unsortedLifts.isNotEmpty)
            FlatRow(
              icon: AppIcons.history,
              label: c.sortRow,
              subtitle: c.sortRowSub.replaceAll(
                '{n}',
                '${unsortedLifts.length}',
              ),
              onTap: () => context.push('/data/sort'),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              44,
              FlatSection.margin,
              0,
            ),
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: context.tokens.size.title,
                  fontWeight: context.tokens.weight.bold,
                  color: context.tokens.muted,
                  height: 1.3,
                ),
                children: [
                  TextSpan(text: '${c.otherShareBefore} '),
                  // Schlift as a share sheet shows it: its icon, its name.
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // The icon's ground is the page's: a darker
                          // circle round it shows its edge.
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: context.tokens.muted),
                            ),
                            child: const ClipOval(
                              child: Image(
                                image: _appIcon,
                                width: 44,
                                height: 44,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            c.otherShareApp,
                            style: TextStyle(
                              fontSize: context.tokens.size.small,
                              fontWeight: context.tokens.weight.bold,
                              color: context.tokens.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextSpan(text: ' ${c.otherShareAfter}'),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              36,
              FlatSection.margin,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.supported,
                  style: TextStyle(
                    fontSize: context.tokens.size.body,
                    fontWeight: context.tokens.weight.bold,
                    color: context.tokens.muted,
                  ),
                ),
                const SizedBox(height: 6),
                for (final app in c.supportedApps)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      app,
                      style: TextStyle(
                        fontSize: context.tokens.size.body,
                        color: context.tokens.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The section's action as a row: a spinner while it works, then what it
/// came to under the label.
class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? status;
  final bool working;
  final VoidCallback? onTap;

  const _Action({
    required this.icon,
    required this.label,
    required this.status,
    required this.working,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FlatRow(
      icon: icon,
      label: label,
      subtitle: status,
      trailing: working
          ? SizedBox(
              width: t.size.bodyLg,
              height: t.size.bodyLg,
              child: const CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      onTap: onTap,
    );
  }
}
