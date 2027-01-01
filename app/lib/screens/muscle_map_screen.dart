/// Your muscles now: the body, front and back, each muscle as worked as
/// its week's sets have it and striped while it recovers, and under it
/// each muscle's sets against its band and the hours it has left. Opened
/// from the body on Home; everything is Home's, already loaded.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../logic/body_week.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/body/body_face.dart';
import '../widgets/body/body_figure_picker.dart';
import '../widgets/common/flat.dart';
import '../widgets/figure.dart';
import '../widgets/week_bar.dart' show Stripes;
import 'home/volume_card.dart';
import 'program/muscles_screen.dart' show editMuscles;

/// Open the muscle map: everything on it is Home's, already loaded.
Future<void> openMuscleMap(BuildContext context) =>
    context.push<void>('/muscles');

class MuscleMapScreen extends StatefulWidget {
  const MuscleMapScreen({super.key});

  @override
  State<MuscleMapScreen> createState() => _MuscleMapScreenState();
}

class _MuscleMapScreenState extends State<MuscleMapScreen> {
  /// The muscle tapped in the bars, picked out on the body; tapped again,
  /// none.
  String? _focus;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final home = context.watch<WorkoutProvider>().home;
    final week = home == null ? null : bodyWeek(home);
    // Small enough that the body, its key and the first muscles fit on
    // one screen.
    final figureHeight = MediaQuery.sizeOf(context).height * 0.36;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(n.bodyLoad),
        actions: [
          IconButton(
            tooltip: n.editMuscles,
            onPressed: () => editMuscles(context),
            icon: Icon(AppIcons.edit, size: t.size.title),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (home != null) ...[
            FlatSection(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: SizedBox(
                          height: figureHeight,
                          child: BothSides(
                            shares: week!.shares,
                            striped: week.striped,
                            focus: _focus == null ? null : shownOn(_focus!),
                            label: copy.musclePage.figure,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _Legend(),
                    ],
                  ),
                  const Positioned(top: -8, left: -6, child: BodyFaceToggle()),
                  const Positioned(
                    top: -8,
                    right: -6,
                    child: BodyFigurePicker(),
                  ),
                ],
              ),
            ),
            FlatSection(
              child: VolumeCard(
                volume: home.volume,
                recovery: home.recovery,
                boxed: false,
                selected: _focus,
                onTap: (key) =>
                    setState(() => _focus = _focus == key ? null : key),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What the body's colours and stripes mean: a strip from no sets to the
/// top of a muscle's weekly band, and a striped swatch for recovering.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = copy.next.legend;
    final label = TextStyle(fontSize: t.size.caption, color: t.muted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // The fill: none, a little, the top of the band.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(
                  borderRadius: t.brXs,
                  gradient: LinearGradient(
                    colors: [
                      t.surfaceHigh,
                      Color.lerp(t.surfaceHigh, t.primary, 0.15)!,
                      t.primary,
                    ],
                    stops: const [0, 0.02, 1],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(l.none, style: label),
                  const Spacer(),
                  Text(l.target, style: label),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        // The stripes: still recovering.
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: t.brXs,
              child: SizedBox(width: 28, height: 8, child: const Stripes()),
            ),
            const SizedBox(height: 4),
            Text(l.recovering, style: label),
          ],
        ),
      ],
    );
  }
}
