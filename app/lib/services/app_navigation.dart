/// Opening pages and dialogs from beside the app's navigator: the workout
/// bar and the side menu are laid out next to it, not under it, so
/// `Navigator.of` and go_router's lookups find nothing from there.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'error_modal_service.dart';

/// The navigator of the shell: home and the pages over it. Dialogs and the
/// pages that cover the shell are on the root one
/// ([ErrorModalService.rootNavigatorKey]).
final shellNavigatorKey = GlobalKey<NavigatorState>();

/// A context to open pages and dialogs from, for [context]: itself under a
/// navigator; the app's navigator's when it sits beside it.
BuildContext pageContext(BuildContext context) =>
    Navigator.maybeOf(context) != null
    ? context
    : ErrorModalService.rootNavigatorKey.currentContext ?? context;

/// [pageContext] for something the workout bar opens. The bar can be tapped
/// with a dialog or a page open over the shell; that closes first, as back
/// would close it, or what is opened next would come up underneath. With
/// [home], so do the pages pushed over the shell's own, to leave the
/// workout itself on show.
BuildContext barContext(BuildContext context, {bool home = false}) {
  final page = pageContext(context);
  if (identical(page, context)) return page;
  for (final navigator in [
    ErrorModalService.rootNavigatorKey,
    if (home) shellNavigatorKey,
  ]) {
    // The router's own pages stay: it takes those away itself.
    navigator.currentState?.popUntil((route) => route.settings is Page);
  }
  return page;
}

/// The path of the router's page at [context]: the one it is in or, beside
/// the app's navigator, the one on top. Null outside the router (the
/// tutorial's sandbox).
String? routerPath(BuildContext context) {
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
