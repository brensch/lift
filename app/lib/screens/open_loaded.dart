/// How a page that shows something read comes in: read first, then open
/// with it, so the page is whole on its first frame, never a spinner that
/// fills in. What the phone holds (the core, the device) reads in a few
/// ms; the tap waits that long, not the page.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../services/app_logger.dart';
import '../logic/busy.dart';

/// How long a tap waits for it: what the server is asked for can take far
/// longer on a gym's signal, and the page then says it is loading.
const _patience = Duration(seconds: 1);

/// The pages being read for: tapped again meanwhile, one opens, not two.
final _opening = <String>{};

/// Read [read], then open [path] with it as the route's `extra` (the
/// page's `loaded`). If it can't be read, or not soon, the page opens without it and
/// reads it itself, saying if it can't.
Future<T?> openLoaded<T>(
  BuildContext context,
  String path,
  Future<Object?> Function() read,
) async {
  if (!_opening.add(path)) return null;
  Object? loaded;
  try {
    loaded = await Busy.during(read().timeout(_patience));
  } catch (e) {
    AppLogger.instance.warn(
      'Pages',
      'page not read before opening',
      error: e,
      fields: {'path': path},
    );
  } finally {
    _opening.remove(path);
  }
  if (!context.mounted) return null;
  return context.push<T>(path, extra: loaded);
}

/// Runs [read] for a page about to open, called [page] here: false when it is
/// already being read for, and so is about to open anyway.
Future<bool> readyOnce(String page, Future<void> Function() read) async {
  if (!_opening.add(page)) return false;
  try {
    await read();
    return true;
  } finally {
    _opening.remove(page);
  }
}

/// The route's `extra` as a [T], if that is what it is.
T? loadedAs<T>(GoRouterState state) {
  final extra = state.extra;
  return extra is T ? extra : null;
}
