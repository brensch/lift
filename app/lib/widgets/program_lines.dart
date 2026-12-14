/// The programme pages' parts: tabs under a title for the versions of what
/// it sets (its usual settings, each phase's, a workout's); a table's
/// column heads; and each setting, or each thing of the programme, on one
/// line: what, its value (with where it comes from when it is borrowed),
/// and in a phase column what the running phase makes it.
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// The running phase's column: as wide on every line as in the band.
const double _phaseColumn = 76;

/// The room at a line's end for its mark or grip.
const double _end = 28;

/// A small quiet label, for a value of its own (a weight's share).
class Tag extends StatelessWidget {
  final String text;
  final bool strong;

  const Tag(this.text, {super.key, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: strong ? t.primary : t.surfaceHigh,
        borderRadius: BorderRadius.circular(t.radiusXs),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: t.size.caption,
          fontWeight: t.weight.bold,
          color: strong ? t.onPrimary : t.muted,
        ),
      ),
    );
  }
}

/// The versions of what a page sets, as tabs under its title: its usual
/// settings, each phase's, each workout's (after a line, from
/// [breakBefore]). The one shown is filled; the phase running now has a
/// dot.
class VersionTabs extends StatelessWidget {
  /// Each tab: its name, and whether it is the phase running now.
  final List<(String, bool)> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  /// The first tab after the line; -1 for none.
  final int breakBefore;

  const VersionTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
    this.breakBefore = -1,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin - 4,
          10,
          FlatSection.margin - 4,
          10,
        ),
        child: Row(
          children: [
            for (final (i, (name, running)) in tabs.indexed) ...[
              if (i == breakBefore)
                Container(
                  width: 1,
                  height: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: t.outline,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Material(
                  color: i == selected ? t.text : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    side: BorderSide(color: i == selected ? t.text : t.outline),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (running) ...[
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: t.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: t.size.small,
                              fontWeight: t.weight.bold,
                              color: i == selected ? t.background : t.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A table's heads, over its columns: plain words, no band; the running
/// phase's in its colour, over the lines' phase column.
class ColumnHeads extends StatelessWidget {
  final String label;
  final String value;
  final double labelWidth;

  /// The running phase's name, heading its column; null with none.
  final String? phase;

  const ColumnHeads({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 104,
    this.phase,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(
      fontSize: t.size.caption,
      fontWeight: t.weight.bold,
      color: t.muted,
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        14,
        FlatSection.margin - 4,
        6,
      ),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(label, style: style),
          ),
          Expanded(child: Text(value, style: style)),
          if (phase case final phase?)
            SizedBox(
              width: _phaseColumn,
              child: Text(
                phase,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: style.copyWith(color: t.primary),
              ),
            ),
          const SizedBox(width: _end),
        ],
      ),
    );
  }
}

/// One setting, or one thing of the programme, on a line: its [label] in
/// a column of [labelWidth] (the line's subject when [strongLabel]); its
/// [value] (grey when [quiet]: borrowed, or nothing of its own), with
/// [detail] after it, small and grey; with [phaseColumn],
/// what the running phase makes it ([now], orange) in that column; then
/// [tags], then [trailing], or a chevron when it opens.
class ProgramLine extends StatelessWidget {
  final String label;
  final String value;
  final String? detail;
  final bool quiet;
  final bool strongLabel;
  final bool phaseColumn;
  final String? now;
  final List<Widget> tags;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double labelWidth;

  const ProgramLine({
    super.key,
    required this.label,
    required this.value,
    this.detail,
    this.quiet = false,
    this.strongLabel = false,
    this.phaseColumn = false,
    this.now,
    this.tags = const [],
    this.trailing,
    this.onTap,
    this.labelWidth = 104,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final body = TextStyle(fontSize: t.size.body, fontWeight: t.weight.bold);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.hairline)),
        ),
        padding: const EdgeInsets.only(
          left: FlatSection.margin,
          right: FlatSection.margin - 4,
        ),
        child: Row(
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body.copyWith(color: strongLabel ? t.text : t.muted),
              ),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: body.copyWith(color: quiet ? t.muted : t.text),
                    ),
                    if (detail case final detail?)
                      TextSpan(
                        text: '  $detail',
                        style: TextStyle(
                          fontSize: t.size.small,
                          color: t.muted,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ...tags,
            if (phaseColumn)
              SizedBox(
                width: _phaseColumn,
                child: Text(
                  now ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: body.copyWith(color: t.primary),
                ),
              ),
            SizedBox(
              width: _end,
              child: Align(
                alignment: Alignment.centerRight,
                child:
                    trailing ??
                    (onTap == null
                        ? null
                        : Icon(AppIcons.forward, size: 16, color: t.muted)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
