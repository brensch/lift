/// The app's flat building blocks: full-width sections split by hairlines,
/// and full-width tabs with an orange rule under the chosen one. Pages are
/// built from these rather than cards and shadows, so every screen reads as
/// the same set of simple lines.
library;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import 'even_row.dart';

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

/// One full-width block of a page: an optional [label] as its heading,
/// the [child] in the page margins, and a hairline under it that runs edge
/// to edge.
class FlatSection extends StatelessWidget {
  final String? label;
  final Widget child;

  /// The child runs edge to edge, from right under the [label] to
  /// the divider (a chart, a grid whose vertical lines must meet both),
  /// instead of sitting in the margins.
  final bool flush;

  const FlatSection({
    super.key,
    this.label,
    required this.child,
    this.flush = false,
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
          if (label != null) FlatHeading(label!),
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
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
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
      decoration: BoxDecoration(border: RowLines(t.hairline)),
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

  /// Before everything, in the icon's place (a drag handle).
  final Widget? leading;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// A size up, for the menu: its rows are the app's pages. There they
  /// stand alone: no chevron after them, no line under them.
  final bool large;

  /// How tall it is, where the page fits its rows to the screen (the
  /// menu); taller only when its words are. Else as its padding makes it.
  final double? height;

  /// Off when what it does is said by [trailing] (a plus that adds) rather
  /// than a page it opens.
  final bool chevron;

  const FlatRow({
    super.key,
    this.icon,
    this.leading,
    required this.label,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.large = false,
    this.height,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = Text(
      label,
      style: TextStyle(
        fontSize: large ? t.size.title : t.size.bodyLg,
        fontWeight: t.weight.bold,
        color: t.text,
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: height == null ? 14 : 4,
          ),
          constraints: BoxConstraints(minHeight: height ?? 0),
          decoration: BoxDecoration(
            border: large ? null : RowLines(t.hairline),
          ),
          child: Row(
            children: [
              ?leading,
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
                    // In a row of a set height a long name shrinks to one
                    // line rather than wrap past it.
                    if (height == null)
                      name
                    else
                      FittedBox(fit: BoxFit.scaleDown, child: name),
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

/// The name of a group of rows, where a page has more than one group: big
/// plain words in the margin, no band, over the first row's line.
class FlatHeading extends StatelessWidget {
  final String text;

  const FlatHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        22,
        FlatSection.margin,
        10,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.title,
          fontWeight: t.weight.bold,
          color: t.text,
        ),
      ),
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

  /// On a coloured bar; null for the theme's.
  final Color? color;

  const PageTitle(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    // The app bar's title style, so a sheet's title matches a page's.
    style: Theme.of(context).appBarTheme.titleTextStyle?.copyWith(color: color),
  );
}

/// Figures in a full-width grid, [columns] to a row: each a label (in its
/// colour, or muted) over its value, the cells split by hairlines that meet the lines above and below.
class FlatMetricGrid extends StatelessWidget {
  final List<(String, String, Color?)> metrics;

  final int columns;

  /// Lines along the grid's top and bottom; off where a heading band's
  /// line (or a section's) already runs there.
  final bool topLine;
  final bool bottomLine;

  const FlatMetricGrid({
    super.key,
    required this.metrics,
    this.columns = 3,
    this.topLine = false,
    this.bottomLine = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget cell((String, String, Color?) m, {required bool last}) => Expanded(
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
            border: RowLines(
              t.hairline,
              over: i > 0 || topLine,
              under: i + columns >= metrics.length && bottomLine,
            ),
          ),
          child: EvenRow(
            children: [
              for (var j = i; j < i + columns; j++)
                j < end
                    ? cell(metrics[j], last: j == i + columns - 1)
                    : const Expanded(child: SizedBox()),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// A page pushed over the one it's opened from: the app's one way to ask
/// for something or show more. The app's page header ([title] in the app
/// bar, its back arrow, any [actions]) over [child]. [child] scrolls when
/// it's longer than the screen, unless [scrolls] is false for a child that
/// has its own list.
class FlatPage extends StatelessWidget {
  final String? title;
  final List<Widget>? actions;
  final bool scrolls;

  /// Pinned under the page, however far it scrolls: its buttons.
  final Widget? footer;
  final Widget child;

  const FlatPage({
    super.key,
    this.title,
    this.actions,
    this.scrolls = true,
    this.footer,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: title == null ? null : PageTitle(title!),
      actions: actions,
    ),
    body: SafeArea(
      top: false,
      child: footer == null
          ? _body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _body),
                footer!,
              ],
            ),
    ),
  );

  Widget get _body => scrolls
      ? SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: child,
        )
      : child;
}

/// [page] (a [FlatPage]) pushed over the page [context] is on, whole
/// screen: back, a swipe back on iOS, or `Navigator.pop(context, value)`
/// from inside closes it, and what it was popped with is returned. [root]
/// puts it over the whole app (the menu and a join request's banner too);
/// never over the workout bar, which is below every page. [name] names
/// the route for page tracking (unnamed routes aren't tracked).
Future<T?> pushPage<T>(
  BuildContext context, {
  required WidgetBuilder page,
  bool root = false,
  String? name,
}) => Navigator.of(context, rootNavigator: root).push<T>(
  MaterialPageRoute<T>(
    settings: RouteSettings(name: name),
    builder: page,
  ),
);

/// Rows changed on a page. [rows] is given what to change them with: it
/// makes the change on the page underneath ([change]) and draws both
/// again; and the page's own context, to close it.
Future<void> editRows(
  BuildContext context,
  String title, {
  required void Function(VoidCallback) change,
  required List<Widget> Function(
    BuildContext page,
    void Function(VoidCallback) set,
  )
  rows,
}) => pushPage<void>(
  context,
  page: (page) => StatefulBuilder(
    builder: (_, redraw) => FlatPage(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows(page, (made) {
          change(made);
          redraw(() {});
        }),
      ),
    ),
  ),
);

/// One of a few choices as a full-width row: its label over a quieter
/// line, and a tick when it's the one chosen (no chevron: it opens
/// nothing). Without [onTap] it's shown but not choosable.
class PickRow extends StatelessWidget {
  final String label;
  final String sub;
  final bool selected;
  final VoidCallback? onTap;

  const PickRow({
    super.key,
    required this.label,
    required this.sub,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: selected ? t.primary.withValues(alpha: 0.08) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: FlatSection.margin,
            vertical: 12,
          ),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: t.size.bodyLg,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: TextStyle(
                          fontSize: t.size.small,
                          color: t.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Visibility.maintain(
                visible: selected,
                child: Icon(
                  AppIcons.check,
                  size: t.size.title,
                  color: t.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A line of text typed on a page, opening on [initial]: what it holds
/// when the page closes, however it closes. With [lines] over 1 it is room
/// for that many, and Enter starts a new one.
Future<String> askText(
  BuildContext context, {
  required String title,
  required String initial,
  String? hint,
  int? maxLength,
  int lines = 1,
}) async {
  var text = initial;
  await pushPage<void>(
    context,
    page: (_) => _TextPage(
      title: title,
      initial: initial,
      hint: hint,
      maxLength: maxLength,
      lines: lines,
      onChanged: (t) => text = t,
    ),
  );
  return text;
}

/// [askText]'s page. It owns the field's controller, so the field keeps
/// it while the page slides away.
class _TextPage extends StatefulWidget {
  final String title;
  final String initial;
  final String? hint;
  final int? maxLength;
  final int lines;
  final ValueChanged<String> onChanged;

  const _TextPage({
    required this.title,
    required this.initial,
    required this.hint,
    required this.maxLength,
    required this.lines,
    required this.onChanged,
  });

  @override
  State<_TextPage> createState() => _TextPageState();
}

class _TextPageState extends State<_TextPage> {
  late final _field = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FlatPage(
    title: widget.title,
    child: FlatSection(
      child: TextField(
        controller: _field,
        autofocus: true,
        minLines: widget.lines,
        maxLines: widget.lines,
        maxLength: widget.maxLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: widget.hint,
          counterText: '',
          border: const OutlineInputBorder(),
        ),
        onChanged: widget.onChanged,
        onSubmitted: (_) => Navigator.pop(context),
      ),
    ),
  );
}
