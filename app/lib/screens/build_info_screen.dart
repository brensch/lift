import 'dart:io' show Platform;
import '../gen/copy.dart';
import '../widgets/common/flat.dart';
import '../widgets/common/quiet_link.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../services/wearable_bridge_service.dart';
import '../theme/theme_spec.dart';
import 'open_loaded.dart';

const _gitHash = String.fromEnvironment('GIT_HASH', defaultValue: 'dev');

class BuildInfoScreen extends StatefulWidget {
  /// What the page shows, read before it opened ([openBuildInfo]).
  final BuildInfo? loaded;

  const BuildInfoScreen({super.key, this.loaded});

  @override
  State<BuildInfoScreen> createState() => _BuildInfoScreenState();
}

/// The app, the phone and the watch, as the page shows them.
typedef BuildInfo = ({
  PackageInfo packageInfo,
  Map<String, String> deviceInfo,
  bool watchAvailable,
  String? watchVersion,
  WatchClockSync? clockSync,
});

/// Read what Build info shows.
Future<BuildInfo> readBuildInfo(WearableBridgeService wearBridge) async {
  final packageInfo = await PackageInfo.fromPlatform();
  final deviceInfo = await _getDeviceInfo();
  final watchAvailable = await wearBridge.isWatchAppAvailable();
  final watchVersion = await wearBridge.watchVersion();
  WatchClockSync? clockSync;
  if (watchAvailable) {
    clockSync = await wearBridge.getWatchClockSync();
  }
  return (
    packageInfo: packageInfo,
    deviceInfo: deviceInfo,
    watchAvailable: watchAvailable,
    watchVersion: watchVersion,
    clockSync: clockSync,
  );
}

/// Open Build info loaded ([openLoaded]).
Future<void> openBuildInfo(BuildContext context) {
  final wearBridge = context.read<WearableBridgeService>();
  return openLoaded(context, '/build-info', () => readBuildInfo(wearBridge));
}

class _BuildInfoScreenState extends State<BuildInfoScreen> {
  PackageInfo? _packageInfo;
  Map<String, String> _deviceInfo = {};
  bool _watchAvailable = false;
  String? _watchVersion;
  WatchClockSync? _clockSync;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  Future<void> _load() async {
    final info = await readBuildInfo(context.read<WearableBridgeService>());
    if (mounted) setState(() => _show(info));
  }

  void _show(BuildInfo info) {
    _packageInfo = info.packageInfo;
    _deviceInfo = info.deviceInfo;
    _watchAvailable = info.watchAvailable;
    _watchVersion = info.watchVersion;
    _clockSync = info.clockSync;
    _loaded = true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.buildInfo.title)),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              // A pixel on top: room for the first heading band's top line.
              padding: const EdgeInsets.only(top: 1, bottom: 24),
              children: [
                _Section(
                  title: copy.buildInfo.app,
                  entries: {
                    'Version':
                        '${_packageInfo?.version ?? '?'} (${_packageInfo?.buildNumber ?? '?'})',
                    copy.buildInfo.gitHash: _gitHash,
                    'Package': _packageInfo?.packageName ?? '?',
                    'Server': _serverInfo,
                  },
                ),
                _Section(title: copy.buildInfo.device, entries: _deviceInfo),
                _Section(
                  title: copy.buildInfo.watch,
                  entries: {
                    'Installed': _watchAvailable ? 'Yes' : 'No',
                    'Version': _watchVersion ?? copy.buildInfo.watchUnheard,
                    if (_clockSync != null) ...{
                      copy.buildInfo.clockDelta: '${_clockSync!.deltaMs}ms',
                      copy.buildInfo.roundTrip: '${_clockSync!.roundTripMs}ms',
                    },
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: QuietLink(
                    label: copy.buildInfo.copy,
                    onPressed: () {
                      final buf = StringBuffer();
                      buf.writeln(
                        'Version: ${_packageInfo?.version} (${_packageInfo?.buildNumber})',
                      );
                      buf.writeln('Git: $_gitHash');
                      buf.writeln('Package: ${_packageInfo?.packageName}');
                      buf.writeln('Server: $_serverInfo');
                      for (final e in _deviceInfo.entries) {
                        buf.writeln('${e.key}: ${e.value}');
                      }
                      buf.writeln(
                        '${copy.buildInfo.watchInstalled}: $_watchAvailable',
                      );
                      buf.writeln(
                        '${copy.buildInfo.watchVersion}: ${_watchVersion ?? copy.buildInfo.watchUnheard}',
                      );
                      if (_clockSync != null) {
                        buf.writeln(
                          '${copy.buildInfo.clockDelta}: ${_clockSync!.deltaMs}ms',
                        );
                        buf.writeln(
                          '${copy.buildInfo.roundTrip}: ${_clockSync!.roundTripMs}ms',
                        );
                      }
                      Clipboard.setData(ClipboardData(text: buf.toString()));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(copy.buildInfo.copied)),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  String get _serverInfo {
    const host = String.fromEnvironment('SERVER_HOST', defaultValue: '');
    const port = String.fromEnvironment('SERVER_PORT', defaultValue: '');
    if (host.isNotEmpty) return '$host:$port';
    return 'default';
  }
}

/// A section: its heading band, then a full-width row a fact, the name on
/// the left and the value on the right.
class _Section extends StatelessWidget {
  final String title;
  final Map<String, String> entries;

  const _Section({required this.title, required this.entries});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlatHeading(title),
        for (final e in entries.entries)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.hairline)),
            ),
            child: Row(
              children: [
                Text(
                  e.key,
                  style: TextStyle(fontSize: t.size.body, color: t.muted),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    e.value,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: t.mono(
                      TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

Future<Map<String, String>> _getDeviceInfo() async {
  final plugin = DeviceInfoPlugin();
  if (Platform.isAndroid) {
    final info = await plugin.androidInfo;
    return {
      'Device': '${info.manufacturer} ${info.model}',
      copy.buildInfo.androidVersion:
          '${info.version.release} (SDK ${info.version.sdkInt})',
      copy.buildInfo.securityPatch: info.version.securityPatch ?? 'unknown',
    };
  } else if (Platform.isIOS) {
    final info = await plugin.iosInfo;
    return {
      'Device': '${info.name} (${info.model})',
      copy.buildInfo.iosVersion: info.systemVersion,
    };
  }
  return {'Platform': Platform.operatingSystem};
}
