/// The menu's own parts: you at the top, as a banner in your colour with
/// your emoji (tap to edit your profile), and under it your lifetime
/// totals.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../logic/foods.dart';
import '../logic/session_state.dart';
import '../logic/user_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'split_bar.dart';
import 'common/even_row.dart';

class MenuProfile extends StatelessWidget {
  final VoidCallback onEditProfile;

  const MenuProfile({super.key, required this.onEditProfile});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final auth = context.watch<AuthProvider>();
    final bannerColor = profileColorFromHex(auth.profileColorHex);
    return // You, as the workout's status box has you: your emoji on a block of
    // your colour, your name beside it. Tap to edit your profile.
    Material(
      color: t.panel,
      child: InkWell(
        onTap: onEditProfile,
        child: Container(
          height: 56,
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 56,
                alignment: Alignment.center,
                color: bannerColor,
                child: Text(
                  normalizedProfileEmoji(auth.profileEmoji),
                  style: TextStyle(fontSize: t.size.display, height: 1),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    auth.username ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.titleLg,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
              ),
              // Says the row edits your profile.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Icon(AppIcons.edit, size: t.size.title, color: t.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Your totals across every finished workout, on one line: how many, how
/// long and the calories burned counted in a food (burgers until you pick
/// another: tap it for the foods page, when the server lets the app
/// record that), then that
/// time split into lifting, resting and yapping. Under the banner, at the
/// top of the menu.
class MenuLifetime extends StatefulWidget {
  /// Opens the food the calories are counted in, given the lifetime's
  /// calories: the menu closes and the page opens over the page under it.
  final void Function(int kcal) onPickFood;

  const MenuLifetime({super.key, required this.onPickFood});

  @override
  State<MenuLifetime> createState() => _MenuLifetimeState();
}

class _Totals {
  final int workouts;
  final int seconds;
  final int lifting;
  final int resting;
  final int yapping;
  final int kcal;

  const _Totals(
    this.workouts,
    this.seconds,
    this.lifting,
    this.resting,
    this.yapping,
    this.kcal,
  );
}

class _MenuLifetimeState extends State<MenuLifetime> {
  /// The last totals loaded and whose they are, so reopening the menu
  /// shows them at once, and never someone else's after a logout.
  static (String?, _Totals)? _cached;
  _Totals? _totals;

  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthProvider>().userId;
    if (_cached case (final id, final totals) when id == userId) {
      _totals = totals;
    }
    _load(userId);
  }

  Future<void> _load(String? userId) async {
    try {
      final all = await context
          .read<WorkoutServiceWrapper>()
          .listWorkoutSummaries();
      // Summed in ms, kept in whole seconds.
      var duration = 0, lifting = 0, resting = 0, yapping = 0;
      var kcal = 0.0;
      for (final w in all) {
        duration += w.summary.durationMs.toInt();
        lifting += w.summary.liftingMs.toInt();
        resting += w.summary.restingMs.toInt();
        yapping += w.summary.yappingMs.toInt();
        kcal += w.summary.kcal;
      }
      final totals = _Totals(
        all.length,
        duration ~/ 1000,
        lifting ~/ 1000,
        resting ~/ 1000,
        yapping ~/ 1000,
        kcal.round(),
      );
      _cached = (userId, totals);
      if (mounted) setState(() => _totals = totals);
    } catch (e) {
      debugPrint('Menu totals failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final totals = _totals;
    final settings = context.watch<SettingsProvider>();
    final food = settings.food;
    // Only once there is something to pick from.
    final pickFood = totals != null && settings.foods.isNotEmpty
        ? () => widget.onPickFood(totals.kcal)
        : null;

    TextStyle figure(double size) => t.mono(
      TextStyle(
        fontSize: size,
        fontWeight: t.weight.medium,
        color: t.text,
        height: 1.05,
      ),
    );

    // A figure under its label, in the cells of a row split by hairlines.
    // [size] is the figure's (else the headline's); [width] a fixed width
    // (else the rest of the row).
    Widget cell(
      String label,
      String value, {
      double? size,
      double? width,
      bool last = false,
      VoidCallback? onTap,
    }) {
      final box = Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
        decoration: BoxDecoration(
          border: Border(
            right: last ? BorderSide.none : BorderSide(color: t.hairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, style: t.label()),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: figure(size ?? t.size.headline),
              ),
            ),
          ],
        ),
      );
      final tappable = onTap == null
          ? box
          : InkWell(key: ValueKey('cell-$label'), onTap: onTap, child: box);
      return width == null
          ? Expanded(child: tappable)
          : SizedBox(width: width, child: tappable);
    }

    // Rows of big figures, every one at one size: the largest at which
    // each row's fit across it together. A row is split between its
    // figures as wide as each is, so a hairline between two sits wherever
    // that puts it.
    // A cell's label, its figure, and what a tap on it does.
    Widget shared(
      List<List<(String, String, VoidCallback?)>> rows,
    ) => LayoutBuilder(
      builder: (context, constraints) {
        const pad = 24.0; // a cell's padding, left and right
        final scaler = MediaQuery.textScalerOf(context);
        double measure(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        double sum(Iterable<double> xs) => xs.fold(0.0, (a, b) => a + b);
        final base = t.size.headline;
        // As the label is drawn: the page's text style, with the label's on it.
        final label = DefaultTextStyle.of(context).style.merge(t.label());
        double room(List<(String, String, VoidCallback?)> cells) =>
            constraints.maxWidth - pad * cells.length - (cells.length - 1);
        // A figure's width grows in step with its size (its letters do; the
        // spacing between them doesn't): measured at two sizes, it is known
        // at every size, so finding the size lays out no more text.
        final half = base / 2;
        double Function(double size) widthOf(String text) {
          final full = measure(text, figure(base));
          final small = measure(text, figure(half));
          return (size) =>
              small + (full - small) * (size - half) / (base - half);
        }

        // Each cell's figure's width at a size, and its label's width.
        final widths = [
          for (final cells in rows)
            [for (final c in cells) (widthOf(c.$2), measure(c.$1, label))],
        ];
        // A cell is as wide as its figure or its label, whichever is
        // wider, and labels don't shrink: the figures' size is the largest
        // at which every row's cells fit, labels and all, so no figure is
        // squeezed smaller than the rest by its cell.
        List<double> needs(int row, double size) => [
          for (final (figure, label) in widths[row])
            math.max(figure(size), label),
        ];
        bool fits(double size) =>
            rows.indexed.every((r) => sum(needs(r.$1, size)) <= room(r.$2));
        var size = base;
        while (size > 1 && !fits(size)) {
          size -= 0.5;
        }

        Widget line(int row) {
          final cells = rows[row];
          final needed = needs(row, size);
          final need = sum(needed);
          final spare = math.max(0.0, room(cells) - need);
          return DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.hairline)),
            ),
            child: EvenRow(
              children: [
                for (var i = 0; i < cells.length; i++)
                  cell(
                    cells[i].$1,
                    cells[i].$2,
                    size: size,
                    width: i == cells.length - 1
                        ? null
                        : needed[i] + pad + 1 + spare * needed[i] / need,
                    last: i == cells.length - 1,
                    onTap: cells[i].$3,
                  ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (var row = 0; row < rows.length; row++) line(row)],
        );
      },
    );

    String show(int Function(_Totals) f, String Function(int) fmt) =>
        totals == null ? '–' : fmt(f(totals));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        shared([
          [
            (copy.menu.workouts, show((x) => x.workouts, (v) => '$v'), null),
            (copy.menu.time, show((x) => x.seconds, formatHoursMinutes), null),
            (
              food == null ? '' : foodName(food.key),
              food == null
                  ? '–'
                  : show(
                      (x) => x.kcal,
                      (kcal) => '${foodEmoji(food.key)} ${countIn(kcal, food)}',
                    ),
              pickFood,
            ),
          ],
        ]),
        SplitBar(
          parts: [
            (copy.workout.lifting, totals?.lifting ?? 0, t.lifting),
            (copy.workout.resting, totals?.resting ?? 0, t.resting),
            (copy.workout.yapping, totals?.yapping ?? 0, t.yapping),
          ],
          // A lifetime in few letters: "37:50h".
          format: formatHoursMinutes,
        ),
      ],
    );
  }
}
