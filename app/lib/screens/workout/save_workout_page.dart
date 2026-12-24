/// Ending a workout, on a page of its own: how it went (a rating, which
/// rains its face down the screen when picked), a last note on it, then
/// Save or Discard (back goes back to it). "End workout" opens it, and
/// its time is the end's: the time spent here writing isn't training.
/// Changed on the way, Save asks whether the programme is to match it.
/// Saved, the summary takes its place. Left without saving (back),
/// the note is kept as a draft and the workout goes on.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../gen/workout/v1/settings.pb.dart';
import '../../logic/say_error.dart';
import '../../logic/weight_units.dart';
import '../../providers/auth_provider.dart';
import '../../providers/body_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/app_navigation.dart';
import '../../services/error_modal_service.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/discard_workout_dialog.dart';
import '../../widgets/dialogs/match_program_dialog.dart';
import '../../widgets/emoji_shower.dart';
import '../../logic/clock.dart';

/// Open the save page, the workout ending now: the tap's time. On it
/// already (the bar's button is under it too), it stays as it is.
void openSaveWorkout(BuildContext context) {
  if (routerPath(context) == _path) return;
  context.push(_path, extra: Clock.nowMs());
}

const _path = '/workout/save';

/// The answers to "How was it?", worst to best, by rating: 0 to 4. Each a
/// face and its word.
List<(String, String)> get ratingFaces {
  final c = copy.saveWorkout;
  return [
    (c.rating1Face, c.rating1),
    (c.rating2Face, c.rating2),
    (c.rating3Face, c.rating3),
    (c.rating4Face, c.rating4),
    (c.rating5Face, c.rating5),
  ];
}

class SaveWorkoutPage extends StatefulWidget {
  /// When "End workout" was tapped: the time it is saved as ending.
  final int endedAtMs;

  const SaveWorkoutPage({super.key, required this.endedAtMs});

  @override
  State<SaveWorkoutPage> createState() => _SaveWorkoutPageState();
}

class _SaveWorkoutPageState extends State<SaveWorkoutPage> {
  /// Read up front: on the way out (dispose) the page can't look it up.
  late final WorkoutProvider _wp;

  /// A note on the whole workout left as a draft: this page finishes it.
  late final WorkoutNote? _draft;
  late final TextEditingController _text;

  /// The latest weight, in the person's unit, to type over; and what it was
  /// filled in with: still that, nothing was entered.
  late final BodyProvider _body;
  late final WeightUnit _unit;
  final _weight = TextEditingController();
  String _weightShown = '';

  /// 0 to 4; null until one is picked, and it can't be saved till then.
  /// Once picked it stays picked. A workout saved before ratings has none,
  /// and shows none.
  int? _rating;

  bool _saving = false;

  /// Saved or thrown away: nothing to keep on the way out.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _wp = context.read<WorkoutProvider>();
    _draft = _wp.workout?.notes
        .where((n) => n.draft && n.setId.isEmpty)
        .lastOrNull;
    _text = TextEditingController(text: _draft?.text ?? '');
    _body = context.read<BodyProvider>()..addListener(_showWeight);
    _unit = context.read<SettingsProvider>().weightUnit;
    _showWeight();
  }

  /// Fills in the latest weight (Health may bring a newer one in while the
  /// page is open), never over one being typed.
  void _showWeight() {
    if (_weight.text != _weightShown) return;
    final kg = _body.kg;
    _weightShown = kg <= 0
        ? ''
        : (isMetricUnit(_unit) ? kg : kilogramsToPounds(kg)).toStringAsFixed(1);
    _weight.text = _weightShown;
  }

  /// The weight typed, in kg; null when it's as it was, or no weight.
  double? get _enteredKg {
    if (_weight.text.trim() == _weightShown) return null;
    final typed = parseDisplayWeight(_weight.text);
    if (typed == null || typed <= 0) return null;
    return isMetricUnit(_unit) ? typed : poundsToKilograms(typed);
  }

  @override
  void dispose() {
    _keep();
    _body.removeListener(_showWeight);
    _weight.dispose();
    _text.dispose();
    super.dispose();
  }

  /// Gone back to the workout: what was written is kept as a draft.
  void _keep() {
    if (_done) return;
    final text = _text.text.trim();
    final draft = _draft;
    if (text.isEmpty || text == draft?.text) return;
    final wp = _wp;
    // After the tree is torn down: writing tells the pages to redraw.
    scheduleMicrotask(
      () => wp.writeNote(text, noteId: draft?.id ?? '', draft: true),
    );
  }

  Future<void> _save() async {
    // A second tap while the first is worked out.
    if (_saving) return;
    _saving = true;
    final match = await _wp.programMatch();
    if (!mounted) return;
    final change = match == null
        ? false
        : await askMatchProgram(context, match);
    if (!mounted) return;
    if (change == null) {
      _saving = false;
      return;
    }
    _done = true;
    // Before the end: it is the workout under way that is matched.
    if (change) await _wp.matchProgram();
    if (!mounted) return;
    final atMs = Clock.nowMs();
    final kg = _enteredKg;
    final auth = kg == null ? null : context.read<AuthProvider>();
    if (kg != null) {
      // Before the end: the workout's calories count from it. The workout
      // is saved whatever becomes of the weight.
      try {
        await _body.enter(kg, atMs: atMs, toProfile: false);
      } catch (e) {
        ErrorModalService.showError(sayError(e));
      }
    }
    final text = _text.text.trim();
    final draft = _draft;
    if (text.isNotEmpty) {
      await _wp.writeNote(text, noteId: draft?.id ?? '');
    } else if (draft != null) {
      // Emptied: the draft goes.
      await _wp.writeNote('', noteId: draft.id);
    }
    // The summary takes this page's place once the end is recorded.
    await _wp.endWorkout(endedAtMs: widget.endedAtMs, rating: _rating);
    // Last: the profile changing refreshes the router, which must find this
    // page already gone.
    if (kg != null) unawaited(auth!.saveBodyWeight(kg));
  }

  Future<void> _discard() async {
    if (!await confirmDiscardWorkout(context) || !mounted) return;
    _done = true;
    // Gone, it takes this page with it (closeWorkoutPages).
    await _wp.discardWorkout();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.saveWorkout;
    final wp = context.watch<WorkoutProvider>();
    final workout = wp.workout;
    final faces = ratingFaces;

    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  _Label(c.ratingTitle),
                  // Five faces in a row, nothing around them: the one
                  // picked a size up and in ink, the rest smaller and soft.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        for (var i = 0; i < faces.length; i++)
                          Expanded(
                            child: _Face(
                              face: faces[i].$1,
                              label: faces[i].$2,
                              picked: _rating == i,
                              // Until one is picked, none is set back.
                              dimmed: _rating != null && _rating != i,
                              // Every tap rains it down the screen, again
                              // and again; tapping the one picked keeps it.
                              onTap: (from) {
                                setState(() => _rating = i);
                                showEmojiShower(
                                  context,
                                  faces[i].$1,
                                  from,
                                  level: i,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  _Label(c.noteTitle),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _text,
                      minLines: 4,
                      maxLines: null,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(fontSize: t.size.bodyLg, color: t.text),
                      decoration: InputDecoration(
                        hintText: c.noteHint,
                        counterText: '',
                      ),
                    ),
                  ),
                  // The latest weight, Health's or entered: typed over,
                  // Save records it.
                  _Label(c.latestWeight),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _weight,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: TextStyle(fontSize: t.size.bodyLg, color: t.text),
                      decoration: InputDecoration(
                        hintText: c.latestWeightAdd,
                        suffixText: weightUnitSuffix(_unit),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    // Not till it's rated.
                    onPressed: workout == null || _rating == null
                        ? null
                        : _save,
                    child: Text(c.save),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: workout == null ? null : _discard,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    child: Text(c.discard),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A part's heading, in the page margins.
class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: SectionLabel(text),
  );
}

/// One answer to "How was it?": its face over its word, the picked one
/// marked and the others faded once one is.
class _Face extends StatelessWidget {
  final String face;
  final String label;
  final bool picked;

  /// Another is picked: this one sits back.
  final bool dimmed;

  /// Tapped, with where (its centre, on screen).
  final ValueChanged<Offset> onTap;

  const _Face({
    required this.face,
    required this.label,
    required this.picked,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const quick = Duration(milliseconds: 180);
    return Semantics(
      button: true,
      selected: picked,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final box = context.findRenderObject()! as RenderBox;
          onTap(box.localToGlobal(box.size.center(Offset.zero)));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              // The one picked a size up, with a little spring.
              AnimatedOpacity(
                duration: quick,
                opacity: dimmed ? 0.45 : 1,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  scale: picked
                      ? 1.25
                      : dimmed
                      ? 0.9
                      : 1,
                  child: Text(face, style: TextStyle(fontSize: t.size.titleLg)),
                ),
              ),
              const SizedBox(height: 10),
              // The page's own font: only size, weight and colour change.
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: picked ? t.weight.heavy : t.weight.bold,
                  color: dimmed ? t.muted : t.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
