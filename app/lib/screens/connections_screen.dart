/// Connected apps: the other training apps a person's finished workouts
/// go to (Strava, intervals.icu). The server sends them; this page
/// connects and disconnects them and says how the sending is going.
library;

import 'package:fixnum/fixnum.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/connections.pb.dart';
import '../logic/utils.dart';
import '../services/grpc_client.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/dialogs/confirm_dialog.dart';

/// The connections as the server last listed them: the server's, so the
/// page opens on these and has them again when it answers.
List<Connection>? _last;

/// Open the connected apps. The first time they're read first (briefly: a
/// slow server opens the page reading them); after, it opens on the last.
Future<void> openConnections(BuildContext context) async {
  if (_last == null) {
    try {
      _last = await _list(
        context.read<GrpcClient>(),
      ).timeout(const Duration(milliseconds: 500));
    } catch (_) {
      // The page reads them itself, and says if it can't.
    }
    if (!context.mounted) return;
  }
  await context.push('/connections');
}

Future<List<Connection>> _list(GrpcClient grpc) async =>
    (await grpc.connectionsService.listConnections(
      ListConnectionsRequest(),
    )).connections;

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key});

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen>
    with WidgetsBindingObserver {
  List<Connection>? _connections = _last;
  String? _error;
  ConnectedService? _busy;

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

  /// Back from the browser (Strava's sign-in): read again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      final read = await _list(context.read<GrpcClient>());
      _last = read;
      if (mounted) {
        setState(() {
          _connections = read;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = copy.connections.loadFailed);
    }
  }

  static String _name(ConnectedService s) => switch (s) {
    ConnectedService.CONNECTED_SERVICE_STRAVA => copy.connections.strava,
    _ => copy.connections.intervals,
  };

  Future<void> _connect(Connection c) async {
    if (c.byKey) {
      final connected = await _intervalsDialog();
      if (connected != null && mounted) {
        setState(() {
          _connections = [
            for (final x in _connections ?? const <Connection>[])
              x.service == connected.service ? connected : x,
          ];
          _last = _connections;
        });
      }
      return;
    }
    final grpc = context.read<GrpcClient>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = c.service);
    try {
      final started = await grpc.connectionsService.startConnection(
        StartConnectionRequest(service: c.service),
      );
      await launchUrl(
        Uri.parse(started.url),
        mode: LaunchMode.externalApplication,
      );
      messenger.showSnackBar(
        SnackBar(content: Text(copy.connections.stravaOpened)),
      );
    } catch (_) {
      if (mounted) setState(() => _error = copy.connections.connectFailed);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _disconnect(Connection c) async {
    final t = copy.connections;
    final grpc = context.read<GrpcClient>();
    final sure = await confirmDialog(
      context,
      title: t.disconnectTitle,
      body: t.disconnectBody.replaceAll('{app}', _name(c.service)),
      confirm: t.disconnect,
      cancel: t.cancel,
      destructive: true,
    );
    if (!sure || !mounted) return;
    setState(() {
      _busy = c.service;
      _error = null;
    });
    try {
      await grpc.connectionsService.disconnect(
        DisconnectRequest(service: c.service),
      );
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = t.disconnectFailed);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// intervals.icu's athlete id and key, taken and checked: the connection
  /// made, or null when closed.
  Future<Connection?> _intervalsDialog() {
    final grpc = context.read<GrpcClient>();
    return showDialog<Connection>(
      context: context,
      builder: (_) => _IntervalsDialog(grpc: grpc),
    );
  }

  String _status(Connection c) {
    final t = copy.connections;
    if (!c.available) return t.unavailable;
    if (!c.connected) return c.byKey ? t.intervalsSub : t.stravaSub;
    final who = c.accountName.isEmpty
        ? t.connected
        : t.connectedAs.replaceAll('{name}', c.accountName);
    final sent = c.lastSentAtMs > Int64.ZERO
        ? t.lastSent.replaceAll(
            '{date}',
            dayDate(
              DateTime.fromMillisecondsSinceEpoch(c.lastSentAtMs.toInt()),
            ),
          )
        : t.noneSent;
    final failed = c.lastError.isEmpty
        ? ''
        : '\n${t.lastFailed.replaceAll('{error}', c.lastError)}';
    return '$who\n$sent$failed';
  }

  Widget _row(Connection c) {
    final t = copy.connections;
    final busy = _busy == c.service;
    return FlatRow(
      icon: AppIcons.connected,
      label: _name(c.service),
      subtitle: _status(c),
      trailing: busy
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : !c.available
          ? null
          : c.connected
          ? TextButton(
              onPressed: () => _disconnect(c),
              child: Text(t.disconnect),
            )
          : FilledButton.tonal(
              onPressed: () => _connect(c),
              child: Text(t.connect),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = copy.connections;
    final tokens = context.tokens;
    final connections = _connections;
    return Scaffold(
      appBar: AppBar(title: PageTitle(t.title)),
      body: ListView(
        padding: const EdgeInsets.only(top: 1, bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              t.intro,
              style: TextStyle(color: tokens.muted, fontSize: tokens.size.body),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                _error!,
                style: TextStyle(
                  color: tokens.error,
                  fontSize: tokens.size.body,
                ),
              ),
            ),
          if (connections == null && _error == null)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          for (final c in connections ?? const <Connection>[]) _row(c),
        ],
      ),
    );
  }
}

class _IntervalsDialog extends StatefulWidget {
  final GrpcClient grpc;

  const _IntervalsDialog({required this.grpc});

  @override
  State<_IntervalsDialog> createState() => _IntervalsDialogState();
}

class _IntervalsDialogState extends State<_IntervalsDialog> {
  final _athlete = TextEditingController();
  final _key = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _athlete.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final answer = await widget.grpc.connectionsService.connectWithKey(
        ConnectWithKeyRequest(
          service: ConnectedService.CONNECTED_SERVICE_INTERVALS,
          accountId: _athlete.text.trim(),
          key: _key.text.trim(),
        ),
      );
      if (mounted) Navigator.pop(context, answer.connection);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = copy.connections.connectFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = copy.connections;
    final tokens = context.tokens;
    return AlertDialog(
      title: Text(
        t.intervalsTitle,
        style: TextStyle(fontWeight: tokens.weight.heavy),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.intervalsHelp,
            style: TextStyle(color: tokens.muted, fontSize: tokens.size.body),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _athlete,
            autocorrect: false,
            decoration: InputDecoration(labelText: t.athleteId),
          ),
          TextField(
            controller: _key,
            autocorrect: false,
            obscureText: true,
            decoration: InputDecoration(labelText: t.apiKey),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                style: TextStyle(
                  color: tokens.error,
                  fontSize: tokens.size.body,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(t.connect)),
      ],
    );
  }
}
