/// The selected template, expanded: its lifts with the numbers the workout
/// starts with, how long it takes, and Start.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/common/fitted_title.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../logic/plan_text.dart';
import '../../providers/settings_provider.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/tutorial_target.dart';
import '../next_lift_screen.dart';
import '../../widgets/lift_guide.dart';
import '../../theme/app_icons.dart';
import '../../widgets/common/even_row.dart';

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

  /// A line under its lifts, when there is something to say of them.
  final String? note;

  /// In place of the line under the name (how long it takes, or that it
  /// calibrates): what this workout is.
  final String? lead;

  const SelectedTemplateCard({
    super.key,
    required this.template,
    required this.plan,
    required this.unit,
    required this.recommended,
    required this.isStarting,
    required this.onStart,
    this.boxed = true,
    this.note,
    this.lead,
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
                    FittedTitle(
                      template.name,
                      style: TextStyle(fontWeight: context.tokens.weight.heavy),
                      sizes: [
                        (context.tokens.size.titleLg, 1),
                        (context.tokens.size.title, 1),
                        (context.tokens.size.title, 3),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: lead == null
                ? _Duration(plan: plan ?? TemplatePlan.getDefault())
                : Text(
                    lead!,
                    style: TextStyle(
                      fontSize: context.tokens.size.body,
                      color: context.tokens.muted,
                    ),
                  ),
          ),
          _ExerciseTable(plans: plans, unit: unit),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                note!,
                style: TextStyle(
                  fontSize: context.tokens.size.small,
                  color: context.tokens.muted,
                ),
              ),
            ),
          const SizedBox(height: 10),
          TutorialTarget(
            id: 'home_start',
            radius: context.tokens.brMd,
            child: StartButton(isStarting: isStarting, onStart: onStart),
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
/// Tapped, a lift's page: why, its rule and how it's done. A superset's
/// lifts are joined by a line at the left.
class _ExerciseTable extends StatefulWidget {
  final List<ExercisePlan> plans;
  final WeightUnit unit;

  const _ExerciseTable({required this.plans, required this.unit});

  @override
  State<_ExerciseTable> createState() => _ExerciseTableState();
}

class _ExerciseTableState extends State<_ExerciseTable> {
  /// What was read ahead: the lifts, and whose body their guides show.
  List<String>? _ahead;

  /// Each lift's page shows its guide: read them now, so it opens moving.
  /// Once for the lifts it shows, not each time Home is drawn.
  void _readAhead() {
    final lifts = [for (final p in widget.plans) p.decision.exercise];
    final body = context.select<SettingsProvider?, String>(
      (s) => s?.bodyFigure ?? '',
    );
    final ahead = [body, ...lifts];
    if (listEquals(ahead, _ahead)) return;
    _ahead = ahead;
    for (final lift in lifts) {
      unawaited(precacheLiftGuide(context, lift));
    }
  }

  @override
  Widget build(BuildContext context) {
    final _ExerciseTable(:plans, :unit) = widget;
    final t = context.tokens;
    final style = t.mono(
      TextStyle(
        fontSize: t.size.bodyLg,
        fontWeight: t.weight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: t.text.withValues(alpha: 0.7),
      ),
    );
    _readAhead();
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

    // All a line in columns takes but its name.
    double columns(_PlanParts l) =>
        width(l.sets) + 16 + atW + numberW + (unitW > 0 ? 5 + unitW : 0);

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

    // A superset or circuit: a line down the left joins its lifts, each
    // group its own (a gap between two that follow each other). With one
    // in the workout every row leaves room for it, so the names line up.
    String group(int i) =>
        i < 0 || i >= plans.length ? '' : plans[i].decision.group;
    final grouped = plans.any((p) => p.decision.group.isNotEmpty);
    Widget link(int i) {
      final g = group(i);
      return Padding(
        padding: EdgeInsets.only(
          top: g.isNotEmpty && group(i - 1) != g ? 7 : 0,
          bottom: g.isNotEmpty && group(i + 1) != g ? 7 : 0,
          right: 9,
        ),
        child: SizedBox(
          width: 3,
          child: g.isEmpty ? null : ColoredBox(color: t.primary),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, plan) in plans.indexed)
            InkWell(
              onTap: () => openNextLift(context, plan),
              child: EvenRow(
                children: [
                  if (grouped) link(i),
                  Expanded(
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
                          // Nor one in columns, in large text on a small phone.
                          if (!lines[i].at ||
                              columns(lines[i]) > c.maxWidth * 0.6)
                            // At most most of the row, wrapping past that: a plan
                            // of several runs ("1×5 @ 225, 3×5 @ 80%") never
                            // pushes the name out.
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: c.maxWidth * 0.6,
                              ),
                              child: Text(
                                planLine(plan.decision, unit),
                                style: style,
                                textAlign: TextAlign.right,
                              ),
                            )
                          else ...[
                            // Its own width: everything after the @ is the same
                            // width on every row, so the @s still line up, and the
                            // name has all the room up to this row's numbers.
                            column(
                              width(lines[i].sets),
                              lines[i].sets,
                              right: true,
                            ),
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
                          Icon(AppIcons.info, size: 16, color: t.muted),
                        ],
                      ),
                    ),
                  ),
                ],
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

/// A workout card's START, a spinner while the workout starts.
class StartButton extends StatelessWidget {
  final bool isStarting;
  final VoidCallback onStart;
  const StartButton({
    super.key,
    required this.isStarting,
    required this.onStart,
  });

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
