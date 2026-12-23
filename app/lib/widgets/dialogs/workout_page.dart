import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/workout_provider.dart';
import '../../services/toast.dart';
import '../common/flat.dart';

/// [page] pushed over the whole app (never the workout bar, which is
/// below every page), working on [provider]: the app's, or the tutorial's
/// sandbox one when the tutorial opened it. [name] names the route for
/// page tracking.
Future<T?> pushWorkoutPage<T>(
  BuildContext context, {
  required WorkoutProvider provider,
  required Widget page,
  String? name,
}) {
  // A message still up would sit over this page's own buttons; what it
  // offers is on the workout's page too.
  appMessengerKey.currentState?.hideCurrentSnackBar();
  return pushPage<T>(
    context,
    root: true,
    name: name,
    page: (_) => ChangeNotifierProvider.value(value: provider, child: page),
  );
}
