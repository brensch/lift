/// Your muscles now: the body, front and back, each muscle as worked as
/// its week's sets have it and striped while it recovers, and under it
/// each muscle's sets against its band and the hours it has left. Opened
/// from the body on Home; everything is Home's, already loaded.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/body/body_figure.dart';
import '../widgets/common/flat.dart';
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
    final figure = context.select<SettingsProvider, String>(
      (s) => s.bodyFigure,
    );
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
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: SizedBox(
                          height: figureHeight,
                          child: BodyFigure(
                            volume: home.volume,
                            recovery: home.recovery,
                            figure: figure,
                            focus: _focus,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const BodyLegend(),
                    ],
                  ),
                  const Positioned(top: 0, right: 0, child: _FigurePicker()),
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

/// Which body is drawn, M or F, kept with the account.
class _FigurePicker extends StatelessWidget {
  const _FigurePicker();

  @override
  Widget build(BuildContext context) {
    final c = copy.muscles;
    final settings = context.watch<SettingsProvider>();
    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
        minimumSize: WidgetStatePropertyAll(Size(36, 36)),
      ),
      segments: [
        ButtonSegment(value: 'm', label: Text(c.figureM)),
        ButtonSegment(value: 'f', label: Text(c.figureF)),
      ],
      selected: {settings.bodyFigure},
      onSelectionChanged: (picked) => settings.chooseBodyFigure(picked.single),
    );
  }
}
