/// The last 7 days, every muscle of them: the figure, as orange as each
/// muscle was worked or as it still has to recover, and under it the
/// person's groups on Home, how full each is, to open. Everything on it is
/// Home's, already loaded.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../figure/figure_ink.dart' show figureInk;
import '../../figure/figure_renderer.dart' show figureTone;
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/muscles.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/body/body_figure_picker.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/figure.dart';
import '../../widgets/week_bar.dart';
import 'group_screen.dart';
import 'groups_screen.dart';

class MusclesPage extends StatefulWidget {
  const MusclesPage({super.key});

  @override
  State<MusclesPage> createState() => _MusclesPageState();
}

class _MusclesPageState extends State<MusclesPage> {
  bool _recovering = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.musclePage;
    final home = context.watch<WorkoutProvider>().home ?? GetHomeResponse();
    final groups = [
      for (final standing in home.groups)
        if (Muscles.group(standing.id) case final group?) (group, standing),
    ];
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(c.title),
        actions: [
          IconButton(
            tooltip: c.edit,
            onPressed: () => openMuscleGroups(context),
            icon: Icon(AppIcons.edit, size: t.size.title),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FlatTabs(
            labels: [c.worked, c.recovering],
            selected: _recovering ? 1 : 0,
            onSelect: (i) => setState(() => _recovering = i == 1),
          ),
          FlatSection(
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LiveFigure(
                      shares: {
                        for (final m in home.muscles)
                          m.id: _recovering ? m.recoveryLeft : m.level,
                      },
                      label: c.figure,
                      height: figureHeight(context, 0.4),
                    ),
                    const SizedBox(height: 14),
                    _Legend(recovering: _recovering, groups: groups),
                  ],
                ),
                const Positioned(top: -8, right: -6, child: BodyFigurePicker()),
              ],
            ),
          ),
          if (groups.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin,
                20,
                FlatSection.margin,
                0,
              ),
              child: Column(
                children: [
                  Text(
                    c.noGroups,
                    style: TextStyle(fontSize: t.size.body, color: t.muted),
                  ),
                  TextButton(
                    onPressed: () => openMuscleGroups(context),
                    child: Text(c.edit),
                  ),
                ],
              ),
            )
          else ...[
            if (!_recovering) ...[
              FlatHeading(c.howClose),
              if (leastDone(groups) case final least when least.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FlatSection.margin,
                  ),
                  child: Text(
                    c.leastDone.replaceAll('{groups}', least.join(', ')),
                    style: TextStyle(fontSize: t.size.small, color: t.muted),
                  ),
                ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin - 6,
                10,
                FlatSection.margin - 6,
                0,
              ),
              child: _Grid(
                children: [
                  for (final (group, standing) in groups)
                    _GroupCell(
                      group: group,
                      standing: standing,
                      recovering: _recovering,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The three groups furthest from their weekly sets, least done first; none
/// that has them.
@visibleForTesting
List<String> leastDone(List<(MuscleGroup, GroupStanding)> groups) {
  final short =
      [
        for (final (i, (group, standing)) in groups.indexed)
          if (standing.completion < 0.9999) (i, group, standing.completion),
      ]..sort((a, b) {
        final least = a.$3.compareTo(b.$3);
        return least != 0 ? least : a.$1.compareTo(b.$1);
      });
  return [for (final (_, group, _) in short.take(3)) group.shortName];
}

/// Cells three to a row, two where the text is large, one where it is
/// largest.
class _Grid extends StatelessWidget {
  final List<Widget> children;

  const _Grid({required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // By the size the cell's text is: large sizes grow by less.
      final small = context.tokens.size.small;
      final each = 104 * MediaQuery.textScalerOf(context).scale(small) / small;
      final across = (box.maxWidth / each).floor().clamp(1, 3);
      return Wrap(
        children: [
          for (final child in children)
            SizedBox(width: box.maxWidth / across, child: child),
        ],
      );
    },
  );
}

/// One group: its name and how full it is over a bar of it, or the hours
/// until it has recovered. A tap opens it.
class _GroupCell extends StatelessWidget {
  final MuscleGroup group;
  final GroupStanding standing;
  final bool recovering;

  const _GroupCell({
    required this.group,
    required this.standing,
    required this.recovering,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rested = standing.hoursLeft <= 0;
    final figure = t.mono(
      TextStyle(
        fontSize: t.size.small,
        fontWeight: t.weight.heavy,
        color: t.muted,
      ),
    );
    return InkWell(
      key: Key('group-${group.id}'),
      onTap: () => openMuscleGroup(context, group.id),
      borderRadius: t.brXs,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    group.shortName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  !recovering
                      ? percentText(standing.completion)
                      : rested
                      ? copy.musclePage.rested
                      : '${standing.hoursLeft}h',
                  style: recovering && rested
                      ? TextStyle(fontSize: t.size.small, color: t.muted)
                      : figure,
                ),
              ],
            ),
            if (!recovering)
              WeekBar(
                share: standing.completion,
                fill: standing.completion >= 0.9999 ? t.ready : t.outline,
              ),
          ],
        ),
      ),
    );
  }
}

/// What the figure's orange means, end to end.
class _Legend extends StatelessWidget {
  final bool recovering;
  final List<(MuscleGroup, GroupStanding)> groups;

  const _Legend({required this.recovering, required this.groups});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.musclePage;
    final ink = figureInk(context);
    final label = TextStyle(fontSize: t.size.caption, color: t.muted);
    // The programme's most sets a week: where every muscle's orange is full.
    final most = [
      ...Muscles.standard,
      ...Muscles.groups,
    ].where((g) => !g.ownTarget).firstOrNull?.targetHigh;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Container(
          height: 8,
          decoration: BoxDecoration(
            borderRadius: t.brXs,
            border: Border.all(color: t.hairline),
            // White for none, then as the muscles are coloured: a step up
            // for the first of it.
            gradient: LinearGradient(
              colors: [
                ink.paper,
                ink.paper,
                Color.lerp(ink.paper, ink.most, figureTone(0.001))!,
                ink.most,
              ],
              stops: const [0, 0.06, 0.06, 1],
            ),
          ),
        ),
        Row(
          children: [
            Text(recovering ? c.legendRested : c.legendNone, style: label),
            const Spacer(),
            Text(
              recovering
                  ? c.legendTrained
                  : c.legendFull.replaceAll('{n}', '${most ?? 20}'),
              style: label,
            ),
          ],
        ),
      ],
    );
  }
}
