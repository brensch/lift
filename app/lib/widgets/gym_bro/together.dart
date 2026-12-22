/// You and a gym bro: the sets you did in the same workouts, how much more
/// the two of you yap with each other there, and whether you train better
/// for it.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pb.dart';
import '../../gen/workout/v1/workout.pb.dart' show User;
import '../../logic/session_state.dart' show formatDurationShort;
import '../../logic/user_profile.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import 'lift_table.dart' show FigureCell;

class TogetherSection extends StatelessWidget {
  final User me;
  final User them;
  final TogetherStats stats;

  /// Opens the workouts they did together.
  final VoidCallback onWorkouts;

  const TogetherSection({
    super.key,
    required this.me,
    required this.them,
    required this.stats,
    required this.onWorkouts,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    final compared = stats.mine.hasTogether() || stats.theirs.hasTogether();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 20, 16, 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: t.hairline)),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Text(
                  normalizedProfileEmoji(them.profileEmoji) +
                      normalizedProfileEmoji(me.profileEmoji),
                  style: TextStyle(fontSize: t.size.headline, height: 1.15),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Heading(c.youAnd.replaceAll('{name}', them.name)),
              ),
            ],
          ),
        ),
        if (stats.workouts == 0)
          _Note(c.togetherNone)
        else ...[
          _SetsRow(stats: stats, onTap: onWorkouts),
          _SplitBar(me: me, them: them, stats: stats),
          if (compared) ...[
            _Yap(them: them, stats: stats),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
              child: _Heading(c.better),
            ),
            if (stats.mine.hasTogether())
              _Compared(user: me, name: c.you, side: stats.mine),
            if (stats.theirs.hasTogether())
              _Compared(user: them, name: them.name, side: stats.theirs),
          ] else
            _Note(c.compareNone),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Text(
      text,
      style: TextStyle(
        fontSize: t.size.title,
        fontWeight: t.weight.bold,
        color: t.text,
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Text(
        text,
        style: TextStyle(color: t.muted, fontSize: t.size.body),
      ),
    );
  }
}

/// "412 sets in 23 workouts", and into those workouts.
class _SetsRow extends StatelessWidget {
  final TogetherStats stats;
  final VoidCallback onTap;
  const _SetsRow({required this.stats, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const Key('gym-bro-together'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: t.hairline)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Text(
                        '${stats.mine.sets + stats.theirs.sets}',
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.display,
                            fontWeight: t.weight.regular,
                            height: 1.1,
                            letterSpacing: -1,
                            color: t.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        stats.workouts == 1
                            ? c.setsInOne
                            : c.setsIn.replaceAll('{n}', '${stats.workouts}'),
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: t.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(AppIcons.forward, size: t.size.title, color: t.text),
            ],
          ),
        ),
      ),
    );
  }
}

/// Those sets as one bar: theirs on the left, yours on the right, each in
/// its own colour and as wide as its share.
class _SplitBar extends StatelessWidget {
  final User me;
  final User them;
  final TogetherStats stats;
  const _SplitBar({required this.me, required this.them, required this.stats});

  @override
  Widget build(BuildContext context) {
    final all = stats.mine.sets + stats.theirs.sets;
    // Wide enough for who and how many, however few.
    final share = all == 0
        ? 0.5
        : (stats.theirs.sets / all).clamp(0.36, 0.64).toDouble();
    final theirs = (share * 1000).round();
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          Expanded(
            flex: theirs,
            child: _Share(user: them, name: them.name, sets: stats.theirs.sets),
          ),
          Expanded(
            flex: 1000 - theirs,
            child: _Share(
              user: me,
              name: copy.gymBro.you,
              sets: stats.mine.sets,
              right: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _Share extends StatelessWidget {
  final User user;
  final String name;
  final int sets;

  /// Set from the right edge in.
  final bool right;
  const _Share({
    required this.user,
    required this.name,
    required this.sets,
    this.right = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final colour = profileColorFromHex(user.profileColorHex);
    final ink = t.inkOn(colour);
    final parts = [
      ExcludeSemantics(
        child: Text(
          normalizedProfileEmoji(user.profileEmoji),
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: t.size.headlineLg, height: 1.15),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: right
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$sets',
                maxLines: 1,
                softWrap: false,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.titleLg,
                    fontWeight: t.weight.regular,
                    height: 1.1,
                    color: ink,
                  ),
                ),
              ),
            ),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    ];
    return Container(
      color: colour,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisAlignment: right
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: right ? parts.reversed.toList() : parts,
      ),
    );
  }
}

/// How much longer you both rest with each other: a bar for an average rest
/// each way, what was planned and what ran over it.
class _Yap extends StatelessWidget {
  final User them;
  final TogetherStats stats;
  const _Yap({required this.them, required this.stats});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    final pink = Color.lerp(t.yapping, t.text, 0.2)!;
    final (mine, theirs) = (stats.mine, stats.theirs);
    String named(String line) => line.replaceAll('{name}', them.name);
    final bars = [
      for (final (alone, together, side) in [
        (c.youAlone, named(c.youWith), mine),
        (named(c.nameAlone), named(c.nameWith), theirs),
      ])
        if (side.together.restSeconds > 0 && side.apart.restSeconds > 0) ...[
          (alone, side.plannedRestSeconds, side.apart.restSeconds),
          (together, side.plannedRestSeconds, side.together.restSeconds),
        ],
    ];
    if (bars.isEmpty) return const SizedBox();
    final longest = bars.map((b) => b.$3).reduce((a, b) => a > b ? a : b);
    // Of the two rests of yours on show, so it is what the bars say.
    final more = mine.together.restSeconds > 0 && mine.apart.restSeconds > 0
        ? (mine.together.restSeconds / mine.apart.restSeconds - 1) * 100
        : null;
    final yapped = mine.yappedMs.toInt() ~/ 1000;
    final body = TextStyle(fontSize: t.size.small, color: t.muted);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.panel,
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (more != null && more.round() != 0)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Text(
                    '${more > 0 ? '+' : ''}${more.abs().round()}%',
                    style: t.mono(
                      TextStyle(
                        fontSize: t.size.display,
                        fontWeight: t.weight.regular,
                        height: 1.15,
                        letterSpacing: -1,
                        color: pink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    more.round() < 0 ? c.lessYap : c.moreYap,
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ],
              ),
            ),
          Text.rich(
            TextSpan(
              style: body,
              children: [
                TextSpan(text: c.restKeyBefore),
                TextSpan(
                  text: c.restKeyPlanned,
                  style: TextStyle(color: t.resting, fontWeight: t.weight.bold),
                ),
                TextSpan(text: c.restKeyBetween),
                TextSpan(
                  text: c.restKeyYapping,
                  style: TextStyle(color: pink, fontWeight: t.weight.bold),
                ),
                const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (final (i, (label, planned, rested)) in bars.indexed)
            Padding(
              // Each person's two together.
              padding: EdgeInsets.only(top: i == 2 ? 14 : 6),
              child: _RestBar(
                label: label,
                planned: planned,
                rested: rested,
                longest: longest,
              ),
            ),
          if (yapped >= 60) ...[
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(
                style: TextStyle(fontSize: t.size.body, color: t.text),
                children: [
                  TextSpan(
                    text: formatDurationShort(yapped),
                    style: TextStyle(fontWeight: t.weight.bold),
                  ),
                  TextSpan(text: c.pureChat),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RestBar extends StatelessWidget {
  final String label;
  final int planned;
  final int rested;

  /// The longest of the bars, which fills the width.
  final int longest;
  const _RestBar({
    required this.label,
    required this.planned,
    required this.rested,
    required this.longest,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final on = rested < planned ? rested : planned;
    return Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: t.size.small,
              height: 1.15,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: rested / longest,
              child: SizedBox(
                height: 28,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: on,
                      child: ColoredBox(color: t.resting),
                    ),
                    if (rested > on)
                      Expanded(
                        flex: rested - on,
                        child: ColoredBox(color: t.yapping),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        FigureCell(
          width: 58,
          child: Text(
            '${rested ~/ 60}:${(rested % 60).toString().padLeft(2, '0')}',
            style: t.mono(TextStyle(fontSize: t.size.body, color: t.text)),
          ),
        ),
      ],
    );
  }
}

/// How one of you trains alone and with the other, the better of the two in
/// orange, whichever it is.
class _Compared extends StatelessWidget {
  final User user;
  final String name;
  final TogetherSide side;
  const _Compared({required this.user, required this.name, required this.side});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    final head = TextStyle(fontSize: t.size.small, color: t.muted);
    final (apart, together) = (side.apart, side.together);
    Widget row(Widget label, Widget alone, Widget with_) => Container(
      constraints: const BoxConstraints(minHeight: 42),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.hairline)),
      ),
      child: Row(
        children: [
          Expanded(child: label),
          FigureCell(width: 72, child: alone),
          FigureCell(width: 88, child: with_),
        ],
      ),
    );
    Widget figures(String label, String Function(double) text, double a, b) {
      // As they are shown: a difference nobody can see is none.
      final (alone, with_) = (text(a), text(b));
      Widget figure(String value, bool best) => Text(
        value,
        style: t.mono(
          TextStyle(
            fontSize: t.size.body,
            color: best ? t.primaryText : t.text,
            fontWeight: best ? t.weight.medium : t.weight.regular,
          ),
        ),
      );
      return row(
        Text(
          label,
          style: TextStyle(fontSize: t.size.body, color: t.text),
        ),
        figure(alone, alone != with_ && a > b),
        figure(with_, alone != with_ && b > a),
      );
    }

    String percent(double v) => '${v.round()}%';
    String one(double v) => v.toStringAsFixed(1);
    return Column(
      children: [
        row(
          Row(
            children: [
              ExcludeSemantics(
                child: Text(
                  normalizedProfileEmoji(user.profileEmoji),
                  style: TextStyle(fontSize: t.size.titleLg, height: 1.15),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: t.size.body,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
                ),
              ),
            ],
          ),
          Text(c.alone, style: head),
          Text(c.together, style: head.copyWith(fontWeight: t.weight.bold)),
        ),
        if (apart.hasRepsDonePercent() && together.hasRepsDonePercent())
          figures(
            c.repsDone,
            percent,
            apart.repsDonePercent,
            together.repsDonePercent,
          ),
        figures(c.setsAWorkout, one, apart.sets, together.sets),
        figures(c.recordsInTen, one, apart.recordsInTen, together.recordsInTen),
      ],
    );
  }
}
