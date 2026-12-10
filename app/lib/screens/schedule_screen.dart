/// Schedule: why Home suggests the workout it does, what comes after it
/// and when, and the muscles' week (sets and recovery) it's picked by.
/// Opened from the arrow on Home's Next workout; everything is Home's,
/// already loaded.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../logic/next_due.dart';
import '../logic/rotation_text.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'home/home_screen.dart' show VolumeCard;
import 'program/muscles_screen.dart' show editMuscles;
import '../logic/clock.dart';

/// Open Schedule over Home.
Future<void> openSchedule(BuildContext context) {
  final wp = context.read<WorkoutProvider>();
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/schedule'),
      builder: (_) => ChangeNotifierProvider.value(
        value: wp,
        child: const ScheduleScreen(),
      ),
    ),
  );
}

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final home = context.watch<WorkoutProvider>().home;
    final names = {for (final w in home?.templates ?? const []) w.id: w.name};
    final now = Clock.now();
    final suggested = names[home?.suggestedTemplateId] ?? '';
    final why = home != null && home.hasSuggestionReason()
        ? suggestionLine(home.suggestionReason)
        : '';
    return Scaffold(
      appBar: AppBar(title: PageTitle(n.scheduleTitle)),
      body: ListView(
        padding: const EdgeInsets.only(top: 1, bottom: 24),
        children: [
          if (suggested.isNotEmpty && why.isNotEmpty)
            FlatSection(
              label: n.whyHeading.replaceAll('{workout}', suggested),
              child: Text(
                why,
                style: TextStyle(fontSize: t.size.body, color: t.text),
              ),
            ),
          if (home != null && home.upcoming.isNotEmpty)
            FlatSection(
              label: n.upcomingHeading,
              flush: true,
              child: Column(
                children: [
                  for (final (i, u) in home.upcoming.indexed)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FlatSection.margin,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : Border(top: BorderSide(color: t.hairline)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              names[u.templateId] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: t.size.bodyLg,
                                fontWeight: t.weight.heavy,
                                color: t.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            dueLabel(u.dueAtMs.toInt(), now),
                            style: TextStyle(
                              fontSize: t.size.body,
                              color: i == 0 ? t.primary : t.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (home != null)
            FlatSection(
              label: n.musclesHeading,
              onEdit: () => editMuscles(context),
              child: VolumeCard(
                volume: home.volume,
                recovery: home.recovery,
                boxed: false,
              ),
            ),
        ],
      ),
    );
  }
}
