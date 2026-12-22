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
import '../../gen/workout/v1/group.pb.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../logic/session_state.dart';
import '../../providers/auth_provider.dart';
import '../../providers/follow_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/wearable_bridge_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/menu_button.dart';
import '../../widgets/multiplayer_button.dart';
import '../../widgets/participant_ticker.dart';
import '../../widgets/wordmark.dart';
import '../tutorial_screen.dart';
import 'template_editor.dart';
import 'template_library_sheet.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/next_workout.dart';
import '../muscle_map_screen.dart';
import '../../widgets/waiting_changes.dart';
import '../next_workout_screen.dart';
import '../schedule_screen.dart';
import '../../theme/app_icons.dart';
import '../../logic/clock.dart';
import 'template_card.dart';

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

  Future<void> _start({
    String templateId = '',
    ParticipantStatus? partner,
  }) async {
    if (_isStarting) return;
    setState(() => _isStarting = true);
    try {
      final wearableBridge = context.read<WearableBridgeService>();
      final workoutProvider = context.read<WorkoutProvider>();
      final follow = context.read<FollowProvider?>();
      // No name: the core names it after the template, or 'Workout'. A
      // partner's: theirs, followed.
      final workoutId = partner != null && follow != null
          ? await follow.start(partner)
          : await workoutProvider.startWorkout('', templateId: templateId);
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
    final home = wp.home;

    // WorkoutTab shows the loading and startup-error states; it builds
    // Home only once there is one.
    if (home == null) return const SizedBox.shrink();

    if (home.onboarded && !_tutorialChecked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowTutorial());
    }

    final templates = home.templates;
    final suggestedId = home.suggestedTemplateId;
    // Partners training now: their workouts first, to do with them.
    final follow = context.watch<FollowProvider?>();
    final partners = follow?.partnersTraining ?? const <ParticipantStatus>[];
    final partner = partners
        .where((p) => _partnerId(p) == _selectedTemplateId)
        .firstOrNull;
    final suggested = templates.where((t) => t.id == suggestedId).firstOrNull;

    // Resolve the selection: sticky while valid, otherwise the suggestion,
    // otherwise the first template. '_empty' selects the freestyle card.
    final emptySelected = _selectedTemplateId == _emptyWorkoutId;
    WorkoutTemplate? selected;
    if (!emptySelected && partner == null) {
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
                partners: [
                  for (final p in partners)
                    PartnerChip(
                      partner: p,
                      selected: p == partner,
                      onTap: () =>
                          setState(() => _selectedTemplateId = _partnerId(p)),
                    ),
                ],
                suggested: [
                  // Changes sent, waiting: a line a sender.
                  ...waitingChangeLines(context),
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
            if (partner != null && follow != null)
              _partnerCard(follow, partner, unit)
            else if (emptySelected)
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

  /// [partner]'s workout as yours would start: their lifts planned by your
  /// programme, and which of theirs it hasn't.
  Widget _partnerCard(
    FollowProvider follow,
    ParticipantStatus partner,
    WeightUnit unit,
  ) {
    final lifts = FollowProvider.shapeOf(partner).lifts;
    final plan = follow.planFor(partner);
    final planned = {for (final p in plan?.plans ?? []) p.decision.exercise};
    final skipped = plan == null
        ? const <String>[]
        : [
            for (final lift in lifts)
              if (!planned.contains(lift)) exerciseName(lift),
          ];
    return SelectedTemplateCard(
      template: WorkoutTemplate(
        name: partner.activeWorkout.name,
        exercises: lifts,
      ),
      plan: plan,
      unit: unit,
      recommended: false,
      boxed: false,
      isStarting: _isStarting,
      lead: copy.follow.intro.replaceAll(
        '{username}',
        participantDisplayName(partner),
      ),
      note: skipped.isEmpty
          ? null
          : copy.follow.skipped.replaceAll('{lifts}', skipped.join(', ')),
      onStart: () => _start(partner: partner),
    );
  }
}

/// The selection id of [partner]'s workout.
String _partnerId(ParticipantStatus partner) => 'partner:${partner.user.id}';

/// A partner's workout, to do with them: their emoji and
/// "username: workout" on their colour.
class PartnerChip extends StatelessWidget {
  final ParticipantStatus partner;
  final bool selected;
  final VoidCallback onTap;

  const PartnerChip({
    super.key,
    required this.partner,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fill = participantProfileColor(partner);
    final ink = t.inkOn(fill);
    return _ChipShell(
      selected: selected,
      fill: fill,
      onTap: onTap,
      children: [
        Text(
          participantProfileEmoji(partner),
          style: TextStyle(fontSize: t.size.body, height: 1),
        ),
        const SizedBox(width: 4),
        Text(
          copy.follow.chip
              .replaceAll('{username}', participantDisplayName(partner))
              .replaceAll('{workout}', partner.activeWorkout.name),
          style: TextStyle(
            fontSize: t.size.body,
            fontWeight: t.weight.heavy,
            color: ink,
          ),
        ),
      ],
    );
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

  /// Partners' workouts, before the rotation's.
  final List<Widget> partners;

  /// The chip that opens the saved workouts, after the rotation's.
  final Widget other;

  /// What others suggested, waiting: a row each, a section of their own
  /// above the rotation, only while there's any.
  final List<Widget> suggested;

  const _TemplateChips({
    required this.rotation,
    required this.other,
    this.suggested = const [],
    this.partners = const [],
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
                          : RowLines(t.hairline),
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
                    if (partners.isNotEmpty) ...[
                      wrap(partners),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      l.rotationEmptyHome,
                      style: TextStyle(fontSize: t.size.body, color: t.muted),
                    ),
                    const SizedBox(height: 8),
                    other,
                  ],
                )
              : wrap([...partners, ...rotation, other]),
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
      decoration: BoxDecoration(border: RowLines(context.tokens.hairline)),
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
          StartButton(isStarting: isStarting, onStart: onStart),
        ],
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

  /// The whole chip's colour, selected or not (a partner's); framed in
  /// the app's colour when selected, as every chip is.
  final Color? fill;

  const _ChipShell({
    required this.selected,
    required this.onTap,
    required this.children,
    this.fill,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fill = this.fill;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color:
              fill ??
              (selected
                  ? cs.primary.withValues(alpha: 0.12)
                  : context.tokens.panel),
          borderRadius: context.tokens.brSm,
          border: Border.all(
            color: fill != null
                ? (selected ? cs.primary : fill)
                : selected
                ? cs.primary
                : cs.outline.withValues(alpha: 0.5),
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
      decoration: BoxDecoration(border: RowLines(context.tokens.hairline)),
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
