/// The app's flat building blocks: full-width sections split by hairlines,
/// and full-width tabs with an orange rule under the chosen one. Pages are
/// built from these rather than cards and shadows, so every screen reads as
/// the same set of simple lines.
library;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_spec.dart';

/// A small mono heading: what the section below is.
class SectionLabel extends StatelessWidget {
  final String text;

  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      width: double.infinity,
      child: Text(text, style: t.label()),
    );
  }
}

/// One full-width block of a page: an optional [label] as a heading band,
/// the [child] in the page margins, and a hairline under it that runs edge
/// to edge.
class FlatSection extends StatelessWidget {
  final String? label;
  final Widget child;

  /// A pencil on the [label]'s band, to change what the section shows.
  final VoidCallback? onEdit;

  /// An arrow on the [label]'s band, and the band to tap: a page of its
  /// own that says more.
  final VoidCallback? onOpen;

  /// The child runs edge to edge, from right under the [label]'s band to
  /// the divider (a chart, a grid whose vertical lines must meet both),
  /// instead of sitting in the margins.
  final bool flush;

  const FlatSection({
    super.key,
    this.label,
    required this.child,
    this.flush = false,
    this.onEdit,
    this.onOpen,
  });

  static const double margin = 16;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null)
            FlatHeading(label!, onEdit: onEdit, onOpen: onOpen),
          Padding(
            padding: flush
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: margin, vertical: 14),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Full-width tabs: the labels share the width, the chosen one in ink over
/// an orange rule, a hairline under the lot. For any pick-one-of-a-few
/// control (a date range, a view).
class FlatTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  const FlatTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: t.size.body,
                          fontWeight: t.weight.bold,
                          color: i == selected ? t.text : t.muted,
                        ),
                      ),
                    ),
                    Container(
                      height: 3,
                      color: i == selected ? t.primary : Colors.transparent,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// [FlatTabs] for more labels than fit: they scroll sideways at their own
/// width, the chosen one in ink (or its [colors] entry) over a rule in the
/// same colour, a hairline under the lot. Tapping the chosen one again
/// gives [onSelect] null when [toggles].
class FlatScrollTabs extends StatelessWidget {
  final List<String> labels;
  final int? selected;
  final ValueChanged<int?> onSelect;

  /// Each label's own colour when chosen; the theme's primary when null.
  final List<Color>? colors;
  final bool toggles;

  const FlatScrollTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.colors,
    this.toggles = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(toggles && i == selected ? null : i),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 9),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 3,
                        color: i == selected
                            ? (colors?[i] ?? t.primary)
                            : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: i == selected ? (colors?[i] ?? t.text) : t.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A full-width row: an icon, a label over a quieter line, whatever goes on
/// the right, and a chevron when it opens something. Rows stack with a
/// hairline between them, edge to edge.
class FlatRow extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// A size up, for the menu: its rows are the app's pages. There they
  /// stand alone: no chevron after them, no line under them.
  final bool large;

  /// Off when what it does is said by [trailing] (a plus that adds) rather
  /// than a page it opens.
  final bool chevron;

  const FlatRow({
    super.key,
    this.icon,
    required this.label,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.large = false,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: large
                ? null
                : Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: large ? t.size.titleLg : t.size.title,
                  color: t.text,
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: large ? t.size.title : t.size.bodyLg,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text.rich(
                        t.figuresIn(
                          subtitle!,
                          TextStyle(fontSize: t.size.small, color: t.muted),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                trailing!,
                if (chevron) const SizedBox(width: 8),
              ],
              if (onTap != null && !large && chevron)
                Icon(AppIcons.forward, color: t.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A section heading over full-width rows: the label in the margin, on a
/// darker band than the rows with a hairline above and below, so headings
/// and content tell apart.
class FlatHeading extends StatelessWidget {
  final String text;

  /// A pencil at the band's right, to change what's under it.
  final VoidCallback? onEdit;

  /// An arrow at the band's right, and the whole band to tap: a page of
  /// its own.
  final VoidCallback? onOpen;

  const FlatHeading(this.text, {super.key, this.onEdit, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final band = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 9),
          decoration: BoxDecoration(
            color: t.headingBand,
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: onEdit == null && onOpen == null
              ? SectionLabel(text)
              : Row(
                  children: [
                    Expanded(child: SectionLabel(text)),
                    // The whole band's height to tap, not just the icon.
                    if (onEdit != null)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onEdit,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 24),
                          child: Icon(
                            AppIcons.edit,
                            size: t.size.title,
                            color: t.muted,
                          ),
                        ),
                      ),
                    if (onOpen != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 24),
                        child: Icon(
                          AppIcons.goTo,
                          size: t.size.title,
                          color: t.muted,
                        ),
                      ),
                  ],
                ),
        ),
        // The top line a pixel up, over the hairline that ends the row
        // above, so the two read as one line rather than a doubled one.
        Positioned(
          top: -1,
          left: 0,
          right: 0,
          height: 1,
          child: ColoredBox(color: t.hairline),
        ),
      ],
    );
    return onOpen == null
        ? band
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: band,
          );
  }
}

/// A headline number over its label, at the top of a page.
class HeadStat extends StatelessWidget {
  final String value;
  final String label;

  /// The number's text size; the theme's titleLg when null.
  final double? size;
  final Color? color;

  /// Set flush right (the right of a row), not left.
  final bool end;

  const HeadStat(
    this.value,
    this.label, {
    super.key,
    this.size,
    this.color,
    this.end = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: t.mono(
            TextStyle(
              fontSize: size ?? t.size.titleLg,
              fontWeight: t.weight.heavy,
              height: 1,
              color: color,
            ),
          ),
        ),
        Text(
          label,
          style: TextStyle(color: t.muted, fontSize: t.size.small),
        ),
      ],
    );
  }
}

/// A page's (or sheet's) title: capitals, in the app bar's title style —
/// the buttons' face, regular weight.
class PageTitle extends StatelessWidget {
  final String text;

  const PageTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    // The app bar's title style, so a sheet's title matches a page's.
    style: Theme.of(context).appBarTheme.titleTextStyle,
  );
}

/// Figures in a full-width grid, [columns] to a row: each a label (in its
/// colour, or muted) over its value, and under that its note if it has one,
/// the cells split by hairlines that meet the lines above and below.
class FlatMetricGrid extends StatelessWidget {
  final List<(String, String, Color?)> metrics;

  /// A line under each metric's value, by position; null for none.
  final List<String?>? notes;
  final int columns;

  /// Lines along the grid's top and bottom; off where a heading band's
  /// line (or a section's) already runs there.
  final bool topLine;
  final bool bottomLine;

  const FlatMetricGrid({
    super.key,
    required this.metrics,
    this.notes,
    this.columns = 3,
    this.topLine = false,
    this.bottomLine = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget cell(
      (String, String, Color?) m,
      String? note, {
      required bool last,
    }) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
        decoration: BoxDecoration(
          border: Border(
            right: last ? BorderSide.none : BorderSide(color: t.hairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.$1, style: t.label(color: m.$3)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                m.$2,
                maxLines: 1,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.titleLg,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
                ),
              ),
            ),
            if (note != null)
              Text(
                note,
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
          ],
        ),
      ),
    );

    final rows = <Widget>[];
    for (var i = 0; i < metrics.length; i += columns) {
      final end = (i + columns).clamp(0, metrics.length);
      rows.add(
        Container(
          decoration: BoxDecoration(
            border: Border(
              top: i == 0 && !topLine
                  ? BorderSide.none
                  : BorderSide(color: t.hairline),
              bottom: i + columns >= metrics.length && bottomLine
                  ? BorderSide(color: t.hairline)
                  : BorderSide.none,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + columns; j++)
                  j < end
                      ? cell(metrics[j], notes?[j], last: j == i + columns - 1)
                      : const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// A sheet that may be taller than the screen leaves it: [top] (its
/// handle and title) stays put and [child] scrolls under it. The scroll
/// takes a drag only when [child] overflows (not a primary scroll view,
/// which always would), so on a sheet that fits a drag anywhere pulls it
/// down, and on one that doesn't a drag on [top] does.
class SheetScroll extends StatelessWidget {
  final Widget top;
  final Widget child;

  const SheetScroll({
    super.key,
    this.top = const SheetTop(),
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      top,
      Flexible(child: SingleChildScrollView(primary: false, child: child)),
    ],
  );
}

/// The top of a sheet: the app's handle ([AppTheme.sheetHandle]), and
/// under it [title] if there is one, plain, no band.
class SheetTop extends StatelessWidget {
  final String? title;

  const SheetTop({super.key, this.title});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTheme.sheetHandle(context, gap: title == null ? 12 : 4),
        if (title case final title?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              8,
              FlatSection.margin,
              8,
            ),
            child: Text(
              title,
              style: TextStyle(
                fontSize: t.size.bodyLg,
                fontWeight: t.weight.heavy,
                color: t.text,
              ),
            ),
          ),
      ],
    );
  }
}

/// A line of text typed in a sheet, opening on [initial]: what it holds
/// when the sheet closes, however it closes.
Future<String> askText(
  BuildContext context, {
  required String title,
  required String initial,
  String? hint,
}) async {
  var text = initial;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => _TextSheet(
      title: title,
      initial: initial,
      hint: hint,
      onChanged: (t) => text = t,
    ),
  );
  return text;
}

/// [askText]'s sheet. It owns the field's controller, so the field keeps
/// it while the sheet slides away.
class _TextSheet extends StatefulWidget {
  final String title;
  final String initial;
  final String? hint;
  final ValueChanged<String> onChanged;

  const _TextSheet({
    required this.title,
    required this.initial,
    required this.hint,
    required this.onChanged,
  });

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _field = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTop(title: widget.title),
            FlatSection(
              child: TextField(
                controller: _field,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  border: const OutlineInputBorder(),
                ),
                onChanged: widget.onChanged,
                onSubmitted: (_) => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
