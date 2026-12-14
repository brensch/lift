/// The programme pages' parts, one table: a band under the title says
/// which version of it the page is (its usual settings, a phase's, a
/// workout's) and heads the running phase's column; under it each setting,
/// or each thing of the programme, on one line: what, its value (with
/// where it comes from when it is borrowed), and in the phase's column what
/// the phase makes it now.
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

/// Under a page's title: which version of it this is ("Usual settings",
/// "Phase: Strength"), and over the lines' phase column the phase running,
/// tapped to what it does here.
class LevelHeader extends StatelessWidget {
  final String text;

  /// The running phase's name, heading its column; null with none.
  final String? phase;
  final VoidCallback? onPhase;

  const LevelHeader(this.text, {super.key, this.phase, this.onPhase});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(
      fontSize: t.size.small,
      fontWeight: t.weight.bold,
      color: t.text,
    );
    return Container(
      color: t.headingBand,
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        8,
        FlatSection.margin - 4,
        8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (phase case final phase?)
            GestureDetector(
              onTap: onPhase,
              child: SizedBox(
                width: _phaseColumn,
                child: Text(
                  phase,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: style.copyWith(color: t.primary),
                ),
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
/// what the running phase makes it ([now], orange) in that column, tapped
/// ([onNow]) to where the phase sets it; then
/// [tags], then [trailing], or a chevron when it opens.
class ProgramLine extends StatelessWidget {
  final String label;
  final String value;
  final String? detail;
  final bool quiet;
  final bool strongLabel;
  final bool phaseColumn;
  final String? now;
  final VoidCallback? onNow;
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
    this.onNow,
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
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: now == null ? null : onNow,
                child: SizedBox(
                  width: _phaseColumn,
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      now ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: body.copyWith(color: t.primary),
                    ),
                  ),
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
