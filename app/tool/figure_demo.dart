/// Only the figure, one move after another: to see it on a phone or a
/// simulator with nobody signed in. `flutter run -t tool/figure_demo.dart`.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_view.dart';
import 'package:schlift/theme/app_theme.dart';

void main() => runApp(const _Demo());

class _Demo extends StatefulWidget {
  const _Demo();

  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  static const _moves = ['squat', 'chin_up', 'push_up', 'crunch'];
  int _at = 0;
  late final Timer _next = Timer.periodic(
    const Duration(seconds: 10),
    (_) => setState(() => _at = (_at + 1) % _moves.length),
  );

  @override
  void initState() {
    super.initState();
    _next.isActive;
  }

  @override
  void dispose() {
    _next.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: AppTheme.theme,
    home: Scaffold(
      body: SafeArea(
        child: FigureView(key: ValueKey(_at), move: _moves[_at]),
      ),
    ),
  );
}
