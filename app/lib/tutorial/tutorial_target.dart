/// Marks a widget the tutorial can point at. Outside a tutorial it costs
/// nothing: no registry above, no registration. Inside one, the widget's
/// context is registered under [id] so the overlay can scroll to it and
/// measure its box. Ids are plain strings and live in app/copy.yaml, so
/// the copy file and the screens agree on what can be highlighted.
library;

import 'package:flutter/widgets.dart';

class TutorialRegistry extends ChangeNotifier {
  final Map<String, BuildContext> _targets = {};
  final Map<String, ModalRoute<Object?>?> _routes = {};

  /// The corners of [id]'s widget, so the highlight is its shape.
  BorderRadius radiusFor(String id) {
    final widget = contextFor(id)?.widget;
    return widget is TutorialTarget ? widget.radius : BorderRadius.zero;
  }

  /// How far past its box [id]'s highlight reaches.
  double growFor(String id) {
    final widget = contextFor(id)?.widget;
    return widget is TutorialTarget ? widget.grow : 0;
  }

  /// The page [id]'s widget is on.
  ModalRoute<Object?>? routeFor(String id) => _routes[id];

  BuildContext? contextFor(String id) {
    final ctx = _targets[id];
    return ctx != null && ctx.mounted ? ctx : null;
  }

  void register(String id, BuildContext context, ModalRoute<Object?>? route) {
    _routes[id] = route;
    if (identical(_targets[id], context)) return;
    _targets[id] = context;
    // Measurement happens after layout; just tell listeners something moved.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hasListeners) notifyListeners();
    });
  }

  void unregister(String id, BuildContext context) {
    if (!identical(_targets[id], context)) return;
    _targets.remove(id);
    _routes.remove(id);
  }
}

class TutorialScope extends InheritedWidget {
  final TutorialRegistry registry;

  const TutorialScope({
    super.key,
    required this.registry,
    required super.child,
  });

  static TutorialRegistry? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TutorialScope>()?.registry;

  @override
  bool updateShouldNotify(TutorialScope oldWidget) =>
      registry != oldWidget.registry;
}

class TutorialTarget extends StatefulWidget {
  final String id;
  final Widget child;

  /// The child's corners: the highlight cut to the same shape.
  final BorderRadius radius;

  /// How far past the child the highlight reaches, where the child alone
  /// would be a tight fit.
  final double grow;

  const TutorialTarget({
    super.key,
    required this.id,
    required this.child,
    this.radius = BorderRadius.zero,
    this.grow = 0,
  });

  @override
  State<TutorialTarget> createState() => _TutorialTargetState();
}

class _TutorialTargetState extends State<TutorialTarget> {
  TutorialRegistry? _registry;
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final registry = TutorialScope.maybeOf(context);
    if (registry != _registry) {
      _registry?.unregister(widget.id, context);
      _registry = registry;
    }
    _route = _registry == null ? null : ModalRoute.of(context);
    _registry?.register(widget.id, context, _route);
  }

  @override
  void didUpdateWidget(TutorialTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _registry?.unregister(oldWidget.id, context);
      _registry?.register(widget.id, context, _route);
    }
  }

  @override
  void dispose() {
    _registry?.unregister(widget.id, context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
