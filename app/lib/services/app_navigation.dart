/// Opening pages and dialogs from beside the app's navigator: the workout
/// bar and the side menu are laid out next to it, not under it, so
/// `Navigator.of` and go_router's lookups find nothing from there.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../tutorial/sandbox_pages.dart';
import 'error_modal_service.dart';

/// The navigator of the shell: home and the pages over it. Dialogs and the
/// pages that cover the shell are on the root one
/// ([ErrorModalService.rootNavigatorKey]).
final shellNavigatorKey = GlobalKey<NavigatorState>();

/// A context to open pages and dialogs from, for [context]: itself under a
/// navigator; the app's navigator's when it sits beside it. In the workout
/// tutorial, its own navigator's.
BuildContext pageContext(BuildContext context) {
  if (SandboxPages.maybeOf(context) case final sandbox?) {
    return sandbox.navigator.currentContext ?? context;
  }
  return Navigator.maybeOf(context) != null
      ? context
      : ErrorModalService.rootNavigatorKey.currentContext ?? context;
}

/// Open something from the workout bar: [open] gets the context to open it
/// from ([pageContext]). The bar can be tapped with a dialog or a page open
/// over the shell; that closes first, as back would close it, or what is
/// opened next would come up underneath. A page that asks before it closes
/// (changes not saved) asks, and nothing is opened over the question. With
/// [home], the pages pushed over the shell's own close too, to leave the
/// workout itself on show.
Future<void> fromBar(
  BuildContext context,
  void Function(BuildContext page) open, {
  bool home = false,
}) async {
  final page = pageContext(context);
  if (!identical(page, context) && SandboxPages.maybeOf(context) == null) {
    for (final navigator in [
      ErrorModalService.rootNavigatorKey.currentState,
      if (home) shellNavigatorKey.currentState,
    ].nonNulls) {
      while (true) {
        final top = _topRoute(navigator);
        final asks = top?.popDisposition == RoutePopDisposition.doNotPop;
        // The router takes its own pages away itself; of those only the
        // shell's can ask first (the shell, on the root, has them in it).
        final stays =
            top?.settings is Page &&
            !(asks && navigator == shellNavigatorKey.currentState);
        if (top == null || stays) break;
        if (!asks) {
          navigator.pop();
          continue;
        }
        await navigator.maybePop();
        if (top.isActive) return;
      }
    }
  }
  if (page.mounted) open(page);
}

/// The route on top of [navigator], looked at and left there.
Route<dynamic>? _topRoute(NavigatorState navigator) {
  Route<dynamic>? top;
  navigator.popUntil((route) {
    top = route;
    return true;
  });
  return top;
}

/// The path of the router's page at [context]: the one it is in or, beside
/// the app's navigator, the one on top. Null outside the router (the
/// tutorial's sandbox).
String? routerPath(BuildContext context) {
  if (SandboxPages.maybeOf(context) != null) return null;
  final page = pageContext(context);
  if (identical(page, ErrorModalService.rootNavigatorKey.currentContext)) {
    return GoRouter.maybeOf(page)?.state.uri.path;
  }
  try {
    return GoRouterState.of(page).uri.path;
  } on GoError {
    return null;
  }
}
