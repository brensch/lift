import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';

/// The page the app opens on, while Home gets what it shows: SCHLIFT on the
/// app's ground, where the phone's own launch screen has it
/// (scripts/launch_name.py draws that one), so the hand-over can't be
/// seen. Home then opens over it as any page opens.
class LaunchPage extends StatefulWidget {
  const LaunchPage({super.key});

  static final _left = Completer<void>();

  /// Once the page after this one has opened and this one is gone. What
  /// would hold a frame up meanwhile waits for it: on Android a plugin
  /// answers on the thread that draws.
  static Future<void> get left => _left.future;

  @override
  State<LaunchPage> createState() => _LaunchPageState();
}

class _LaunchPageState extends State<LaunchPage> {
  @override
  void dispose() {
    if (!LaunchPage._left.isCompleted) LaunchPage._left.complete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.background,
      body: Center(
        child: Text(
          copy.launch.name,
          textScaler: TextScaler.noScaling,
          style: t.wordmark(TextStyle(fontSize: t.size.titleLg, color: t.text)),
        ),
      ),
    );
  }
}
