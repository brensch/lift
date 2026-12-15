/// Home: your templates, your weekly volume, and one suggestion.
///
/// A template is an ordered list of exercises and nothing else — the core
/// plans sets, reps, rest and weight in the time the user has, so every
/// card here shows the numbers the workout will actually start with, and
/// why. The chips are in groups: the rotation, the reserves, then New
/// and Manage.
/// The suggestion is the rotation template whose rested muscles are
/// furthest below the 10–20 weekly-set band, and the card says which; it
/// is one tap, never a gate.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../tutorial/tutorial_seen.dart';
import '../../tutorial/tutorial_target.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart';
import '../../gen/workout/v1/group.pb.dart' show TrainingPartner;
import '../../logic/exercises.dart';
import '../../logic/plan_text.dart';
import '../../providers/multiplayer_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/wearable_bridge_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/suggestion_screen.dart';
import '../../widgets/menu_button.dart';
import '../../widgets/multiplayer_button.dart';
import '../../widgets/wordmark.dart';
import '../tutorial_screen.dart';
import 'template_editor.dart';
import 'template_library_sheet.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/next_workout.dart';
import '../muscle_map_screen.dart';
import '../next_lift_screen.dart';
import '../../widgets/lift_guide.dart';
import '../../widgets/user_square.dart';
import '../../widgets/waiting_changes.dart';
import '../next_workout_screen.dart';
import '../schedule_screen.dart';
import '../../theme/app_icons.dart';
import '../../logic/clock.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isStarting = false;
  bool _tutorialChecked = false;
  // Which template card is expanded. Defaults to the suggestion; the user
  // taps the small chips to switch.
  String? _selectedTemplateId;

  /// Home again at midnight: today, the week and what's due move on.
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _atMidnight();
  }

  void _atMidnight() {
    final now = Clock.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _atMidnight();
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  /// First arrival at a working home: show the walkthrough once per account.
  Future<void> _maybeShowTutorial() async {
    if (_tutorialChecked) return;
    _tutorialChecked = true;
    final userId = context.read<AuthProvider>().userId;
    if (userId == null || userId.isEmpty) return;
    if (await TutorialSeen.checkAndMark(userId)) return;
    if (!mounted) return;
    await openTutorial(context);
  }

  Future<void> _refresh() async {
    final auth = context.read<AuthProvider>();
    final userId = auth.userId;
    if (userId == null) return;
    await context.read<WorkoutProvider>().loadActiveWorkout(userId);
  }

  Future<void> _start({String templateId = ''}) async {
    if (_isStarting) return;
    setState(() => _isStarting = true);
    try {
      final wearableBridge = context.read<WearableBridgeService>();
      final workoutProvider = context.read<WorkoutProvider>();
      // No name: the core names it after the template, or 'Workout'.
      final workoutId = await workoutProvider.startWorkout(
        '',
        templateId: templateId,
      );
      if (workoutId != null && mounted) {
        unawaited(_setUpHealthAndWatch(wearableBridge));
      }
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  // Health was granted (or not) once, up front, by PermissionsService; the
  // watch launch needs no prompt of its own.
  Future<void> _setUpHealthAndWatch(WearableBridgeService bridge) async {
    try {
      if (await bridge.isWatchAppAvailable()) {
        await bridge.openWatchApp();
      }
    } catch (e) {
      debugPrint('Auto watch launch failed: $e');
    }
  }

  /// The saved workouts (out of the rotation) and a blank one, in a sheet:
  /// the one tapped is picked.
  Future<void> _pickSaved(List<WorkoutTemplate> saved) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      routeSettings: const RouteSettings(name: 'sheet/saved-workouts'),
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SheetScroll(
          top: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The app's handle, as the end-workout sheet's.
              AppTheme.sheetHandle(context, gap: 0),
              // Titled as the app's other sheets are, the pencil (to
              // manage them) beside it.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 4, 8),
                child: Row(
                  children: [
                    Expanded(child: PageTitle(copy.library.reservesHeading)),
                    IconButton(
                      tooltip: copy.library.sheetTitle,
                      onPressed: () {
                        Navigator.pop(sheet);
                        _editTemplates();
                      },
                      icon: const Icon(AppIcons.edit),
                    ),
                  ],
                ),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final template in saved)
                  TemplateChip(
                    template: template,
                    selected: template.id == _selectedTemplateId,
                    recommended: false,
                    onTap: () => Navigator.pop(sheet, template.id),
                  ),
                _ActionChip(
                  icon: AppIcons.lightning,
                  label: copy.home.emptyChip,
                  selected: _selectedTemplateId == _emptyWorkoutId,
                  onTap: () => Navigator.pop(sheet, _emptyWorkoutId),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedTemplateId = picked);
    }
  }

  /// The Edit sheet: the user's workouts and the library.
  Future<void> _editTemplates() =>
      showTemplateLibrary(context, provider: context.read<WorkoutProvider>());

  /// Edit a workout (null: a new one). Nothing changes until Save.
  Future<void> _editTemplate(WorkoutTemplate? template) => showTemplateEditor(
    context,
    template: template,
    provider: context.read<WorkoutProvider>(),
  );

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final unit = context.watch<SettingsProvider>().weightUnit;
    // Whose square a suggestion shows: only the gym bros, not every
    // change multiplayer has, and only while one waits.
    final suggestions = wp.pendingSuggestions;
    final partners = suggestions.isEmpty
        ? const <TrainingPartner>[]
        : context.select<MultiplayerProvider, List<TrainingPartner>>(
            (m) => m.trainingPartners,
          );
    final home = wp.home;

    // WorkoutTab shows the loading and startup-error states; it builds
    // Home only once there is one.
    if (home == null) return const SizedBox.shrink();

    if (home.onboarded && !_tutorialChecked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowTutorial());
    }

    final templates = home.templates;
    final suggestedId = home.suggestedTemplateId;
    final suggested = templates.where((t) => t.id == suggestedId).firstOrNull;

    // Resolve the selection: sticky while valid, otherwise the suggestion,
    // otherwise the first template. '_empty' selects the freestyle card.
    final emptySelected = _selectedTemplateId == _emptyWorkoutId;
    WorkoutTemplate? selected;
    if (!emptySelected) {
      for (final t in templates) {
        if (t.id == _selectedTemplateId) selected = t;
      }
      if (selected == null && templates.isNotEmpty) {
        selected = templates.firstWhere(
          (t) => t.id == suggestedId,
          orElse: () => templates.first,
        );
      }
    }
    Widget chip(WorkoutTemplate template) => TemplateChip(
      template: template,
      selected: template.id == selected?.id,
      recommended: template.id == suggestedId,
      onTap: () => setState(() => _selectedTemplateId = template.id),
    );

    // Scrolls (and pulls to refresh) only when the content is taller than the
    // screen; when it fits, the page stays put. No stretch at the edges.
    final list = RefreshIndicator(
      onRefresh: _refresh,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: ListView(
          physics: const ClampingScrollPhysics(),
          // Clear of the system's gesture bar, and no more: the last
          // section ends the page.
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Each part of the page is a section the full width, a line
            // under it: no boxes.
            // When the next workout is due, and this week's days.
            if (templates.isNotEmpty)
              TutorialTarget(
                id: 'home_volume',
                child: NextWorkoutSection(
                  dueAtMs: home.suggestionReason.dueAtMs.toInt(),
                  workout: suggested?.name,
                  startedAtMs: [
                    for (final at in home.recentStartedAtMs) at.toInt(),
                  ],
                  onOpen: () => openSchedule(context),
                  onOpenBody: () => openMuscleMap(context),
                  onOpenWhy: suggested == null
                      ? null
                      : () => openNextWorkout(context, suggested),
                  volume: home.volume,
                  recovery: home.recovery,
                  phase: home.hasPhase() ? home.phase : null,
                  laterDueAtMs: [
                    for (final u in home.upcoming.skip(1)) u.dueAtMs.toInt(),
                  ],
                  now: Clock.now(),
                ),
              ),
            TutorialTarget(
              id: 'home_templates',
              child: _TemplateChips(
                suggested: [
                  // What friends sent, waiting: a card a sender.
                  ...waitingChangeCards(context),
                  for (final suggestion in suggestions)
                    _SuggestionRow(
                      // A gym bro's (or their assistant's): them, by
                      // name, and their square; else as it came.
                      user: partners
                          .where(
                            (p) => 'person:${p.user.id}' == suggestion.from,
                          )
                          .map((p) => p.user)
                          .firstOrNull,
                      from: suggestion.fromName,
                      title: suggestion.title,
                      onTap: () => openSuggestion(context, suggestion),
                    ),
                ],
                rotation: [
                  for (final template in templates)
                    if (template.inRotation) chip(template),
                ],
                // The rest (the saved workouts and a blank one) behind one
                // chip at the end, named for the one picked from them.
                other: _ActionChip(
                  icon: AppIcons.expandDown,
                  label: emptySelected
                      ? copy.home.emptyChip
                      : selected != null && !selected.inRotation
                      ? selected.name
                      : copy.home.otherChip,
                  selected:
                      emptySelected ||
                      (selected != null && !selected.inRotation),
                  onTap: () => _pickSaved([
                    for (final template in templates)
                      if (!template.inRotation) template,
                  ]),
                ),
              ),
            ),
            if (emptySelected)
              _EmptyWorkoutCard(
                isStarting: _isStarting,
                onStart: () => _start(),
              )
            else if (selected != null)
              SelectedTemplateCard(
                template: selected,
                plan: wp.templatePlanFor(selected.id),
                unit: unit,
                recommended: selected.id == suggestedId,
                boxed: false,
                isStarting: _isStarting,
                onStart: () => _start(templateId: selected!.id),
              )
            else
              _EmptyState(onCreate: () => _editTemplate(null)),
          ],
        ),
      ),
    );

    return list;
  }
}

/// Home's first row: the wordmark, multiplayer and the menu, a line under
/// them. (The
/// app has no banner; this row is where the menu lives here.) Apart from
/// [HomeScreen] because the wordmark never stops moving.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tokens.hairline)),
      ),
      child: const Padding(
        // Room for the count that stands over the multiplayer button.
        padding: EdgeInsets.fromLTRB(16, 4, 4, 4),
        child: Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: Wordmark()),
            ),
            // Training with others: the sheet to invite, join or leave.
            MultiplayerButton(),
            MenuButton(showCount: false),
          ],
        ),
      ),
    );
  }
}

/// The template chips in two sections: the rotation, then the reserves
/// (the Empty workout chip last) with the action chips under them. An
/// empty rotation says how to fill it.
class _TemplateChips extends StatelessWidget {
  final List<Widget> rotation;

  /// The chip that opens the saved workouts, after the rotation's.
  final Widget other;

  /// What others suggested, waiting: a row each, a section of their own
  /// above the rotation, only while there's any.
  final List<Widget> suggested;

  const _TemplateChips({
    required this.rotation,
    required this.other,
    this.suggested = const [],
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = copy.library;
    Widget wrap(List<Widget> children) =>
        Wrap(spacing: 6, runSpacing: 6, children: children);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // No heading band: each row says what it is, a line under each,
        // and under the last the section's.
        if (suggested.isNotEmpty)
          FlatSection(
            flush: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, row) in suggested.indexed)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: i == suggested.length - 1
                          ? null
                          : Border(bottom: BorderSide(color: t.hairline)),
                    ),
                    child: row,
                  ),
              ],
            ),
          ),
        // No heading: the chips say it. More's sheet edits them.
        FlatSection(
          child: rotation.isEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.rotationEmptyHome,
                      style: TextStyle(fontSize: t.size.body, color: t.muted),
                    ),
                    const SizedBox(height: 8),
                    other,
                  ],
                )
              : wrap([...rotation, other]),
        ),
      ],
    );
  }
}

/// Sentinel selection id for the freestyle "empty workout" card.
const _emptyWorkoutId = '__empty__';

/// The freestyle card: no plan, exercises picked as you go, the app still
/// brings the numbers.
class _EmptyWorkoutCard extends StatelessWidget {
  final bool isStarting;
  final VoidCallback onStart;
  const _EmptyWorkoutCard({required this.isStarting, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      // The same section as the workout it stands in for.
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tokens.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.home.emptyTitle,
            style: TextStyle(
              fontSize: context.tokens.size.titleLg,
              fontWeight: context.tokens.weight.heavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            copy.home.emptyBody,
            style: TextStyle(
              fontSize: context.tokens.size.bodyLg,
              height: 1.4,
              color: cs.onSurface.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 12),
          _StartButton(isStarting: isStarting, onStart: onStart),
        ],
      ),
    );
  }
}

/// A workout card's START, a spinner while the workout starts.
class _StartButton extends StatelessWidget {
  final bool isStarting;
  final VoidCallback onStart;
  const _StartButton({required this.isStarting, required this.onStart});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: isStarting ? null : onStart,
        child: isStarting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                copy.home.start,
                style: TextStyle(
                  fontWeight: context.tokens.weight.heavy,
                  fontSize: context.tokens.size.subtitle,
                ),
              ),
      ),
    );
  }
}

/// A suggestion waiting on Home, one line: "From [🍑] Sam: Push", the
/// square theirs (when they're a gym bro). Tapped, the suggestion, to
/// accept or decline.
class _SuggestionRow extends StatelessWidget {
  final String from;
  final User? user;
  final String title;
  final VoidCallback onTap;

  const _SuggestionRow({
    required this.from,
    required this.user,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // "Suggestion from {user}:": what is either side of the person.
    final [before, after] = copy.suggestions.homeFrom.split('{user}');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          14,
          FlatSection.margin - 4,
          14,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
                  children: [
                    TextSpan(
                      text: '${before.trimRight()} ',
                      style: TextStyle(color: t.muted),
                    ),
                    if (user case final user?)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: UserSquare(
                            user: user,
                            size: 22,
                            emojiSize: t.size.small,
                          ),
                        ),
                      ),
                    // Their name alone: "Sam", not "Sam (via Claude)".
                    TextSpan(text: '${user?.name ?? from}$after '),
                    TextSpan(
                      text: title,
                      style: TextStyle(color: t.primary),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Icon(AppIcons.opensPage, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }
}

/// The shell every Home chip shares: tinted and framed in the primary
/// colour when [selected].
class _ChipShell extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final List<Widget> children;

  const _ChipShell({
    required this.selected,
    required this.onTap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.12)
              : context.tokens.panel,
          borderRadius: context.tokens.brSm,
          border: Border.all(
            color: selected ? cs.primary : cs.outline.withValues(alpha: 0.5),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// A chip-shaped button that sits inline with the template chips.
class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _ChipShell(
      selected: selected,
      onTap: onTap,
      children: [
        Icon(icon, size: 14, color: cs.onSurface.withValues(alpha: 0.7)),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: context.tokens.size.body,
            fontWeight: context.tokens.weight.heavy,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onCreate;
  const _EmptyState({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tokens.hairline)),
      ),
      child: Column(
        children: [
          Text('🏗️', style: TextStyle(fontSize: context.tokens.size.display)),
          const SizedBox(height: 12),
          Text(
            copy.home.noTemplates,
            style: TextStyle(
              fontSize: context.tokens.size.title,
              fontWeight: context.tokens.weight.heavy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            copy.home.noTemplatesBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onCreate, child: Text(copy.home.createOne)),
        ],
      ),
    );
  }
}

// ── Weekly volume ────────────────────────────────────────────────────────────

/// The weekly volume card: one row per muscle carrying three signals on three
/// channels — weekly volume (bar vs the 10–20 band), freshness (a
/// countdown chip until the muscle is recovered), and selection (name
/// color: green = the selected workout hits it and it's ready, amber =
/// it hits it but the muscle isn't recovered yet; untargeted rows dim).
///
/// [proportional] draws shares instead (the Manage sheet's lap of the
/// rotation, which is not a week): each bar against the most-trained muscle's,
/// with no band, no tick, no set count and no recovery chip.
class VolumeCard extends StatelessWidget {
  final List<MuscleVolume> volume;
  final List<MuscleRecoveryStatus> recovery;

  /// Primary muscles of the selected template; empty = nothing selected
  /// (no dimming, no colored names). Not drawn when [proportional].
  final Set<String> highlight;

  /// Bars as shares of the largest, not against the weekly target.
  final bool proportional;

  /// In a panel of its own; false where a section already holds it.
  final bool boxed;

  const VolumeCard({
    super.key,
    required this.volume,
    required this.recovery,
    this.highlight = const {},
    this.proportional = false,
    this.boxed = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (volume.isEmpty) return const SizedBox.shrink();
    final recoveryByMuscle = <String, MuscleRecoveryStatus>{
      for (final entry in recovery) entry.key: entry,
    };
    final most = volume.fold<double>(
      0,
      (most, v) => v.completedSets7d > most ? v.completedSets7d : most,
    );
    return Container(
      padding: boxed ? const EdgeInsets.fromLTRB(14, 12, 14, 10) : null,
      decoration: boxed
          ? BoxDecoration(
              borderRadius: context.tokens.brMd,
              border: Border.all(color: cs.outline.withValues(alpha: 0.5)),
              color: context.tokens.panel,
            )
          : null,
      child: _MuscleGrid(
        cells: [
          for (final entry in volume)
            proportional
                ? _ShareCell(entry: entry, most: most)
                : _WeekCell(
                    entry: entry,
                    recovery: recoveryByMuscle[entry.key],
                    targeted: highlight.contains(entry.key),
                    anySelected: highlight.isNotEmpty,
                  ),
        ],
      ),
    );
  }
}

class _WeekCell extends StatelessWidget {
  final MuscleVolume entry;
  final MuscleRecoveryStatus? recovery;
  final bool targeted;
  final bool anySelected;

  const _WeekCell({
    required this.entry,
    required this.recovery,
    required this.targeted,
    required this.anySelected,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final sets = entry.completedSets7d;
    final low = entry.targetLow.toDouble();
    final high = entry.targetHigh.toDouble();
    // 24 sets across, or more for a muscle the program aims higher at, so
    // its band still fits with room past it.
    final trackMax = high * 1.2 > 24 ? high * 1.2 : 24.0;
    final inBand = sets >= low && sets <= high;
    final over = sets > high;
    final fill = over
        ? t.overdue
        : inBand
        ? t.ready
        : t.outline;
    final recovering = recovery != null && !recovery!.recovered;
    // The selected workout's muscles are picked out in the primary orange.
    final nameColor = targeted ? t.primary : cs.onSurface;

    final cell = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The name, and at the right the hours it is still recovering.
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                muscleShort(entry.key),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: nameColor,
                ),
              ),
            ),
            if (recovering)
              Text(
                '${recovery!.hoursRemaining}h',
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.small,
                    fontWeight: t.weight.heavy,
                    color: targeted ? t.primary : t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 5,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                      borderRadius: t.brXs,
                    ),
                  ),
                  // The target band, tinted.
                  Positioned(
                    left: width * (low / trackMax),
                    width: width * ((high - low) / trackMax),
                    top: 0,
                    bottom: 0,
                    child: ColoredBox(color: t.ready.withValues(alpha: 0.10)),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: width * (sets / trackMax).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: t.brXs,
                      ),
                    ),
                  ),
                  // Tick at the band floor.
                  Positioned(
                    left: width * (low / trackMax) - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: cs.onSurface.withValues(alpha: 0.28),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
    // With a workout selected, untargeted muscles step back.
    return Opacity(opacity: anySelected && !targeted ? 0.45 : 1.0, child: cell);
  }
}

/// The muscles three to a row, each a small name over a thin bar.
class _MuscleGrid extends StatelessWidget {
  final List<Widget> cells;

  const _MuscleGrid({required this.cells});

  static const _perRow = 3;
  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - _gap * (_perRow - 1)) / _perRow;
        return Wrap(
          spacing: _gap,
          runSpacing: 8,
          children: [
            for (final cell in cells) SizedBox(width: width, child: cell),
          ],
        );
      },
    );
  }
}

/// One muscle's share of the most-trained one's sets ([most]): its name
/// and a bar. Nothing else.
class _ShareCell extends StatelessWidget {
  final MuscleVolume entry;
  final double most;

  const _ShareCell({required this.entry, required this.most});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final share = most > 0
        ? (entry.completedSets7d / most).clamp(0.0, 1.0)
        : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          muscleShort(entry.key),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: t.size.small,
            fontWeight: t.weight.bold,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 4,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: t.brXs,
                ),
              ),
              FractionallySizedBox(
                widthFactor: share,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.muted,
                    borderRadius: t.brXs,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Template cards ───────────────────────────────────────────────────────────

/// A small tappable summary of one template: its name and a star on the
/// volume recommendation. The time it takes is on the selected card.
class TemplateChip extends StatelessWidget {
  final WorkoutTemplate template;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;

  const TemplateChip({
    super.key,
    required this.template,
    required this.selected,
    required this.recommended,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _ChipShell(
      selected: selected,
      onTap: onTap,
      children: [
        if (recommended)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Icon(AppIcons.star, size: 14, color: cs.primary),
          ),
        Text(
          template.name,
          style: TextStyle(
            fontSize: context.tokens.size.body,
            fontWeight: context.tokens.weight.heavy,
          ),
        ),
      ],
    );
  }
}

/// The one expanded card: the time the user has, every exercise with the
/// exact numbers the workout will start with and why, the time it should
/// take, and START.
class SelectedTemplateCard extends StatelessWidget {
  final WorkoutTemplate template;

  /// The template planned now; null before the first load.
  final TemplatePlan? plan;
  final WeightUnit unit;
  final bool recommended;

  /// In a panel of its own; false where it is a section of the page.
  final bool boxed;

  final bool isStarting;
  final VoidCallback onStart;

  const SelectedTemplateCard({
    super.key,
    required this.template,
    required this.plan,
    required this.unit,
    required this.recommended,
    required this.isStarting,
    required this.onStart,
    this.boxed = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = recommended ? cs.primary : cs.outline.withValues(alpha: 0.5);
    final plans = plan?.plans ?? const <ExercisePlan>[];

    return Container(
      decoration: boxed
          ? BoxDecoration(
              borderRadius: context.tokens.brMd,
              border: Border.all(color: accent),
              color: context.tokens.panel,
            )
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: context.tokens.hairline),
              ),
            ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.name,
                      style: TextStyle(
                        fontSize: context.tokens.size.titleLg,
                        fontWeight: context.tokens.weight.heavy,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Duration(plan: plan ?? TemplatePlan.getDefault()),
          ),
          _ExerciseTable(plans: plans, unit: unit),
          const SizedBox(height: 10),
          TutorialTarget(
            id: 'home_start',
            radius: context.tokens.brMd,
            child: _StartButton(isStarting: isStarting, onStart: onStart),
          ),
        ],
      ),
    );
  }
}

/// How long the workout takes: "~52 min". A lift never done ramps until
/// a set falls short, so a workout with one has no length to give: the
/// calibration line stands in its place.
class _Duration extends StatelessWidget {
  final TemplatePlan plan;

  const _Duration({required this.plan});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(fontSize: t.size.body, color: t.muted);
    if (plan.plans.any((p) => p.decision.calibration)) {
      return Text(copy.plan.calibration, style: style);
    }
    final seconds = plan.estimatedSeconds;
    if (seconds <= 0) return const SizedBox.shrink();
    return Text.rich(
      t.figuresIn(
        copy.plan.estimate.replaceAll('{min}', '${planMinutes(seconds)}'),
        style.copyWith(fontWeight: t.weight.bold),
      ),
    );
  }
}

/// The template card's lifts: "Squat   3×8 @ 185 lb" a row each, the @s
/// one above another and the units too (the weight's number
/// right-aligned after the @, then its unit, each as wide as its widest
/// entry; the sets before it only as wide as their own). A plan with no
/// single weight ("Ramp from 135 lb") is its own, right-aligned. The
/// name has the rest of the row, and wraps rather than being cut.
/// Tapped, a lift's page: why, its rule and how it's done.
class _ExerciseTable extends StatelessWidget {
  final List<ExercisePlan> plans;
  final WeightUnit unit;

  const _ExerciseTable({required this.plans, required this.unit});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = t.mono(
      TextStyle(
        fontSize: t.size.bodyLg,
        fontWeight: t.weight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: t.text.withValues(alpha: 0.7),
      ),
    );
    // Each lift's page shows its guide: read them now, so it opens moving.
    for (final p in plans) {
      precacheLiftGuide(context, p.decision.exercise);
    }
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text) {
      if (text.isEmpty) return 0;
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width.ceilToDouble() + 1;
      painter.dispose();
      return w;
    }

    final lines = [
      for (final p in plans) _PlanParts.of(planLine(p.decision, unit)),
    ];
    // The columns are the lines with a weight's: "3×8 @ 135 lb". One
    // without ("Ramp from 135 lb", "3×10") is a line of its own at the
    // right, and widens no column.
    final weighed = lines.where((l) => l.at);
    double widest(String Function(_PlanParts) part) =>
        weighed.map((l) => width(part(l))).fold(0, (a, b) => a > b ? a : b);
    final numberW = widest((l) => l.number);
    final unitW = widest((l) => l.unit);
    final atW = width('@');

    Widget column(double w, String text, {bool right = false}) => SizedBox(
      width: w,
      child: Text(
        text,
        style: style,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        textAlign: right ? TextAlign.right : TextAlign.left,
      ),
    );

    return LayoutBuilder(
      builder: (context, c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, plan) in plans.indexed)
            InkWell(
              onTap: () => openNextLift(context, plan),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    // All the room up to its own numbers; a name longer than
                    // that wraps rather than being cut.
                    Expanded(
                      child: Text(
                        exerciseName(plan.decision.exercise),
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!lines[i].at)
                      // At most most of the row, wrapping past that: a plan
                      // of several runs ("1×5 @ 225, 3×5 @ 80%") never
                      // pushes the name out.
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: c.maxWidth * 0.6),
                        child: Text(
                          lines[i].sets,
                          style: style,
                          textAlign: TextAlign.right,
                        ),
                      )
                    else ...[
                      // Its own width: everything after the @ is the same
                      // width on every row, so the @s still line up, and the
                      // name has all the room up to this row's numbers.
                      column(width(lines[i].sets), lines[i].sets, right: true),
                      const SizedBox(width: 6),
                      column(atW, '@'),
                      const SizedBox(width: 10),
                      column(numberW, lines[i].number, right: true),
                      if (unitW > 0) ...[
                        const SizedBox(width: 5),
                        column(unitW, lines[i].unit),
                      ],
                    ],
                    const SizedBox(width: 6),
                    Icon(AppIcons.opensPage, size: 16, color: t.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A plan line in the card's columns: what goes before its @, and after
/// it the weight's number and its unit. One with no single weight ("Ramp
/// from 110 lb", "3×10") is all [sets], and [at] false.
class _PlanParts {
  final String sets;
  final bool at;
  final String number;
  final String unit;

  const _PlanParts(this.sets, this.at, this.number, this.unit);

  factory _PlanParts.of(String line) {
    final at = line.indexOf(' @ ');
    if (at < 0) return _PlanParts(line, false, '', '');
    final weight = line.substring(at + 3);
    // One weight, "135 lb", or it is a line of its own ("1×5 @ 225,
    // 3×5 @ 80%").
    if (weight.split(' ').length > 2) return _PlanParts(line, false, '', '');
    final space = weight.indexOf(' ');
    return space < 0
        ? _PlanParts(line.substring(0, at), true, weight, '')
        : _PlanParts(
            line.substring(0, at),
            true,
            weight.substring(0, space),
            weight.substring(space + 1),
          );
  }
}
