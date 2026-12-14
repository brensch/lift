/// The programme pages' parts: under the title, which version of it the
/// page is (its usual settings, a phase's, a workout's) with what runs over
/// it now; and its settings one to a line, in columns: what, its value,
/// and tags for where the value comes from and what changes it.
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// A small label: where a value comes from (quiet), or what changes it
/// now (strong, the primary colour).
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
/// "Phase: Strength"), and at the end what runs over it now, tappable.
class LevelHeader extends StatelessWidget {
  final String text;
  final List<Widget> tags;

  const LevelHeader(this.text, {super.key, this.tags = const []});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      color: t.headingBand,
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        8,
        FlatSection.margin,
        8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
          ),
          ...tags,
        ],
      ),
    );
  }
}

/// One setting, or one thing of the programme, on one line: its [label]
/// in a column of [labelWidth], its [value] (quiet when it is only
/// borrowed from another level), then [tags], then [trailing] or, tapped,
/// an arrow.
class ProgramLine extends StatelessWidget {
  final String label;
  final String value;
  final bool quiet;
  final List<Widget> tags;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double labelWidth;

  const ProgramLine({
    super.key,
    required this.label,
    required this.value,
    this.quiet = false,
    this.tags = const [],
    this.trailing,
    this.onTap,
    this.labelWidth = 92,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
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
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: t.muted,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: quiet ? t.muted : t.text,
                ),
              ),
            ),
            ...tags,
            const SizedBox(width: 4),
            ?trailing,
            if (trailing == null && onTap != null)
              Icon(AppIcons.opensPage, size: 14, color: t.muted),
          ],
        ),
      ),
    );
  }
}
