/// An achievement won outside a workout, said along the bottom of whatever
/// page is open: a tap opens your own page, where it now is.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pb.dart';
import '../../logic/achievements.dart';
import '../../providers/auth_provider.dart';
import '../../screens/gym_bro_screen.dart';
import '../../services/error_modal_service.dart';
import '../../services/toast.dart';
import '../../theme/theme_spec.dart';
import 'plate.dart';

void showAchievementWon(Achievement won) {
  final said = achievementCopy(won.key, earned: true);
  final messenger = appMessengerKey.currentState;
  if (said == null || messenger == null) return;
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 7),
      padding: EdgeInsets.zero,
      content: InkWell(
        onTap: () {
          messenger.hideCurrentSnackBar();
          final context = ErrorModalService.rootNavigatorKey.currentContext;
          final me = context?.read<AuthProvider>().userId;
          if (context != null && me != null) openGymBro(context, me);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
          child: _Won(won.key, said.$1, said.$2),
        ),
      ),
    ),
  );
}

class _Won extends StatelessWidget {
  final String achievement;
  final String name;
  final String said;
  const _Won(this.achievement, this.name, this.said);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        AchievementPlate(achievement, earned: true, size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                copy.achievements.won,
                style: TextStyle(fontSize: t.size.small),
              ),
              Text(
                name,
                style: TextStyle(
                  fontSize: t.size.bodyLg,
                  fontWeight: t.weight.bold,
                ),
              ),
              Text(said, style: TextStyle(fontSize: t.size.body)),
            ],
          ),
        ),
      ],
    );
  }
}
