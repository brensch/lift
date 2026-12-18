/// Settings → Program → Muscles: the muscles the programme counts, each
/// one's weekly target and recovery, whether Home counts it, and muscles
/// of the person's own. The program's document, changed by hand and
/// checked by the core on Save, as an assistant's edits are.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart' show shareText;
import '../../logic/program_doc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import 'rule_fields.dart';

/// A region's name, from its key.
String regionName(String key) {
  final r = copy.muscles.regions;
  return switch (key) {
    'chest' => r.chest,
    'back' => r.back,
    'shoulders' => r.shoulders,
    'arms' => r.arms,
    'legs' => r.legs,
    'glutes' => r.glutes,
    _ => r.core,
  };
}

/// The muscles: which are tracked and the weekly volume each aims for.
/// The week is counted again on the way back.
Future<void> editMuscles(BuildContext context) async {
  final wp = context.read<WorkoutProvider>();
  final auth = context.read<AuthProvider>();
  final loaded = await documentForEditor(context);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider.value(
        value: wp,
        child: MusclesScreen(loaded: loaded),
      ),
    ),
  );
  final userId = auth.userId;
  if (userId != null) await wp.loadActiveWorkout(userId);
}

class MusclesScreen extends StatefulWidget {
  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const MusclesScreen({super.key, this.loaded});

  @override
  State<MusclesScreen> createState() => _MusclesScreenState();
}

class _MusclesScreenState extends State<MusclesScreen> {
  ProgramDoc? _doc;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json doc) => _doc = ProgramDoc(doc);

  Future<void> _open(String? key) async {
    final loaded = await documentForEditor(context);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MuscleScreen(muscleKey: key, loaded: loaded),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.muscles;
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title), actions: const [AiButton()]),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const LetAiDoIt(),
                if (context.select<AuthProvider, bool>((a) => a.bodyFigureOn))
                  const _BodyFigureRow(),
                for (final m in doc.muscles)
                  FlatRow(
                    label: m['name'] as String,
                    subtitle: _line(doc, m),
                    onTap: () => _open(m['key'] as String),
                  ),
                FlatRow(
                  icon: AppIcons.add,
                  label: c.add,
                  onTap: () => _open(null),
                ),
              ],
            ),
    );
  }

  String _line(ProgramDoc doc, Json m) {
    final c = copy.muscles;
    final band = muscleBand(doc, m);
    final hours = '${muscleHours(doc, m)}';
    if (m['tracked'] == false) {
      return c.untrackedSub.replaceAll('{hours}', hours);
    }
    return c.trackedSub
        .replaceAll('{low}', '${band.$1}')
        .replaceAll('{high}', '${band.$2}')
        .replaceAll('{hours}', hours);
  }
}

/// Which body the muscle map draws, M or F, kept with the account.
class _BodyFigureRow extends StatelessWidget {
  const _BodyFigureRow();

  @override
  Widget build(BuildContext context) {
    final c = copy.muscles;
    final settings = context.watch<SettingsProvider>();
    return FlatRow(
      label: c.figure,
      chevron: false,
      trailing: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 'm', label: Text(c.figureM)),
          ButtonSegment(value: 'f', label: Text(c.figureF)),
        ],
        selected: {settings.bodyFigure},
        onSelectionChanged: (picked) =>
            settings.chooseBodyFigure(picked.single),
      ),
    );
  }
}

/// A muscle's weekly band: its own, or the programme's.
(int, int) muscleBand(ProgramDoc doc, Json m) {
  final own = m['target'] as Json?;
  final volume = doc.doc['volume'] as Json;
  return (
    ((own?['low'] ?? volume['target_low']) as num).toInt(),
    ((own?['high'] ?? volume['target_high']) as num).toInt(),
  );
}

/// The hours a muscle takes to recover: its own, or the programme's.
int muscleHours(ProgramDoc doc, Json m) =>
    ((m['recovery_hours'] ?? (doc.doc['recovery'] as Json)['default_hours'])
            as num)
        .toInt();

/// One muscle, or a new one ([muscleKey] null).
class MuscleScreen extends StatefulWidget {
  final String? muscleKey;

  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const MuscleScreen({super.key, required this.muscleKey, this.loaded});

  @override
  State<MuscleScreen> createState() => _MuscleScreenState();
}

class _MuscleScreenState extends State<MuscleScreen>
    with Unsaved<MuscleScreen> {
  @override
  Object? get editing => _doc == null ? null : [_m, _name.text, _short.text];

  ProgramDoc? _doc;
  late Json _m;
  bool _busy = false;
  final _name = TextEditingController();
  final _short = TextEditingController();

  bool get _isNew => widget.muscleKey == null;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _short]) {
      c.addListener(_typed);
    }
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    super.dispose();
  }

  /// Typing is a change: Save and back look again.
  void _typed() => setState(() {});

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json raw) {
    final doc = ProgramDoc(raw);
    final m = widget.muscleKey == null
        ? <String, dynamic>{'region': 'arms', 'tracked': true}
        : doc.muscle(widget.muscleKey!);
    if (m == null) return;
    _doc = doc;
    _m = m;
    _name.text = m['name'] as String? ?? '';
    _short.text = m['short_name'] as String? ?? '';
  }

  void _tell(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final doc = _doc!;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _tell(copy.muscles.nameNeeded);
      return;
    }
    var short = _short.text.trim();
    if (short.isEmpty) short = name;
    if (short.length > 12) short = short.substring(0, 12);
    if (_isNew) {
      final added = doc.addMuscle(name, short, _m['region'] as String);
      added
        ..['tracked'] = _m['tracked'] ?? true
        ..addAll({
          if (_m['target'] != null) 'target': _m['target'],
          if (_m['recovery_hours'] != null)
            'recovery_hours': _m['recovery_hours'],
        });
    } else {
      _m
        ..['name'] = name
        ..['short_name'] = short;
    }
    setState(() => _busy = true);
    final ok = await saveDocument(context, doc.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Future<void> _remove() async {
    final doc = _doc!;
    if (!doc.removeMuscle(_m['key'] as String)) {
      _tell(copy.muscles.removeBlocked);
      return;
    }
    setState(() => _busy = true);
    final ok = await saveDocument(context, doc.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) {
    final c = copy.muscles;
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(
          _isNew || doc == null ? c.newTitle : _m['name'] as String,
        ),
      ),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [..._fields(doc), ..._lifts(doc)],
                  ),
                ),
                SaveBar(onSave: _save, busy: _busy, edited: edited),
              ],
            ),
    );
  }

  List<Widget> _fields(ProgramDoc doc) {
    final c = copy.muscles;
    final band = muscleBand(doc, _m);
    final ownTarget = _m['target'] != null;
    final ownHours = _m['recovery_hours'] != null;
    return [
      TextFieldRow(controller: _name, label: c.name, maxLength: 40),
      TextFieldRow(controller: _short, label: c.shortName, maxLength: 12),
      FlatHeading(c.region),
      for (final region in regionKeys)
        PickRow(
          label: regionName(region),
          sub: '',
          selected: _m['region'] == region,
          onTap: () => setState(() => _m['region'] = region),
        ),
      SwitchRow(
        label: c.tracked,
        value: _m['tracked'] != false,
        onChanged: (v) => setState(() => _m['tracked'] = v),
      ),
      SwitchRow(
        label: c.ownTarget,
        value: ownTarget,
        onChanged: (v) => setState(() {
          if (v) {
            _m['target'] = {'low': band.$1, 'high': band.$2};
          } else {
            _m.remove('target');
          }
        }),
      ),
      if (ownTarget) ...[
        NumberRow(
          label: c.targetLow,
          value: band.$1,
          min: 0,
          max: band.$2,
          onChanged: (v) =>
              setState(() => (_m['target'] as Json)['low'] = v.toInt()),
        ),
        NumberRow(
          label: c.targetHigh,
          value: band.$2,
          min: band.$1,
          max: 100,
          onChanged: (v) =>
              setState(() => (_m['target'] as Json)['high'] = v.toInt()),
        ),
      ],
      SwitchRow(
        label: c.ownRecovery,
        value: ownHours,
        onChanged: (v) => setState(() {
          if (v) {
            _m['recovery_hours'] = muscleHours(doc, _m);
          } else {
            _m.remove('recovery_hours');
          }
        }),
      ),
      if (ownHours)
        NumberRow(
          label: c.recoveryHours,
          value: muscleHours(doc, _m),
          min: 0,
          max: 240,
          step: 6,
          onChanged: (v) => setState(() => _m['recovery_hours'] = v.toInt()),
        ),
    ];
  }

  List<Widget> _lifts(ProgramDoc doc) {
    if (_isNew) return const [];
    final c = copy.muscles;
    final t = context.tokens;
    final key = _m['key'] as String;
    final lifts = doc.liftsOf(key);
    return [
      FlatHeading(c.liftsHeading),
      if (lifts.isEmpty)
        Padding(
          padding: const EdgeInsets.all(FlatSection.margin),
          child: Text(
            c.liftsNone,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
      for (final lift in lifts)
        FlatRow(
          label: doc.exercise(lift)!['name'] as String,
          subtitle: c.liftShare.replaceAll(
            '{sets}',
            shareText(
              ((doc.exercise(lift)!['weights'] as Json)[key] as num).toDouble(),
            ),
          ),
        ),
      if (lifts.isEmpty)
        FlatRow(icon: AppIcons.delete, label: c.remove, onTap: _remove),
    ];
  }
}

/// A text field as a full-width row.
class TextFieldRow extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final int? maxLength;
  final int maxLines;

  const TextFieldRow({
    super.key,
    required this.controller,
    required this.label,
    this.maxLength,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        8,
        FlatSection.margin,
        8,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: TextField(
        controller: controller,
        maxLength: maxLength,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label, counterText: ''),
      ),
    );
  }
}
