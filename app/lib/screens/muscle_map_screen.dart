/// Your muscles now: the body, front and back, each muscle as worked as
/// its week's sets have it and striped while it recovers, and under it
/// each muscle's sets against its band and the hours it has left. Opened
/// from the body on Home; everything is Home's, already loaded.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/body/body_figure.dart';
import '../widgets/common/flat.dart';
import 'home/home_screen.dart' show VolumeCard;
import 'program/muscles_screen.dart' show editMuscles;

/// Open the muscle map: everything on it is Home's, already loaded.
Future<void> openMuscleMap(BuildContext context) =>
    context.push<void>('/muscles');

class MuscleMapScreen extends StatelessWidget {
  const MuscleMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final home = context.watch<WorkoutProvider>().home;
    return Scaffold(
      appBar: AppBar(title: PageTitle(n.bodyTitle)),
      body: ListView(
        padding: const EdgeInsets.only(top: 1, bottom: 24),
        children: [
          if (home != null) ...[
            // No grey band: a plain heading, the pencil at its right.
            FlatSection(
              // Its own padding: the heading close to the top.
              flush: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  FlatSection.margin,
                  2,
                  FlatSection.margin - 8,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.bodyLoad,
                            style: TextStyle(
                              fontSize: t.size.bodyLg,
                              fontWeight: t.weight.heavy,
                              color: t.text,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: copy.next.editMuscles,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => editMuscles(context),
                          icon: Icon(AppIcons.edit, size: t.size.title),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14, right: 8),
                      child: BodyFigure(
                        volume: home.volume,
                        recovery: home.recovery,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: BodyLegend(),
                    ),
                  ],
                ),
              ),
            ),
            FlatSection(
              child: VolumeCard(
                volume: home.volume,
                recovery: home.recovery,
                boxed: false,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
