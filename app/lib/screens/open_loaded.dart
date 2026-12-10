/// How a page that shows something read comes in: read first, then open
/// with it, so the page is whole on its first frame, never a spinner that
/// fills in. What the phone holds (the core, the device) reads in a few
/// ms; the tap waits that long, not the page.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../logic/busy.dart';

/// Read [read], then open [path] with it as the route's `extra` (the
/// page's `loaded`). If it can't be read the page opens without it and
/// reads it itself, saying if it can't.
Future<T?> openLoaded<T>(
  BuildContext context,
  String path,
  Future<Object?> Function() read,
) async {
  Object? loaded;
  try {
    loaded = await Busy.during(read());
  } catch (e) {
    debugPrint('Reading $path before opening it failed: $e');
  }
  if (!context.mounted) return null;
  return context.push<T>(path, extra: loaded);
}

/// The route's `extra` as a [T], if that is what it is.
T? loadedAs<T>(GoRouterState state) {
  final extra = state.extra;
  return extra is T ? extra : null;
}
