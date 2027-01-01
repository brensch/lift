/// Picking one of a few: the one way every selector in the app asks.
///
/// Two or three short options are a segmented toggle on the row itself
/// ([ChoiceToggle]): one tap changes it, nothing opens. More, or longer,
/// open a menu anchored under the row that was tapped ([askChoice]), which
/// always lands whole on screen. [Choice] decides which, so how a choice
/// looks is decided here and nowhere else.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../program_lines.dart';
import 'flat.dart';

/// One option: its value, its name, and what it does ("" for nothing).
typedef ChoiceOption<T> = (T, String, String);

/// Whether [options] fit on the row as a toggle: two or three, each name
/// short enough to sit beside the others, with nothing more to say about
/// any (what one does needs the menu's room).
bool choiceIsToggle<T>(List<ChoiceOption<T>> options) =>
    options.length >= 2 &&
    options.length <= 3 &&
    options.every((o) => o.$2.length <= _toggleChars && o.$3.isEmpty);

/// The longest name a toggle's segment holds.
const _toggleChars = 10;

/// A choice of one of [options] on a row. [row] builds the row it sits
/// on, given either the [ChoiceToggle] to show in place of its value (two
/// or three short options) or what a tap on it does: open the menu under
/// it. [valueStart] is how far into the row its value begins, so the menu
/// lines up under the value.
class Choice<T> extends StatelessWidget {
  final String title;
  final T? selected;
  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onPicked;
  final double valueStart;
  final Widget Function(Widget? toggle, VoidCallback? open) row;

  const Choice({
    super.key,
    required this.title,
    required this.selected,
    required this.options,
    required this.onPicked,
    required this.row,
    this.valueStart = FlatSection.margin,
  });

  @override
  Widget build(BuildContext context) {
    if (choiceIsToggle(options)) {
      return row(
        ChoiceToggle<T>(
          selected: selected,
          options: options,
          onPicked: onPicked,
        ),
        null,
      );
    }
    // Its own context: the menu opens under this row, not the page.
    return Builder(
      builder: (anchor) => row(null, () async {
        final picked = await askChoice<T>(
          anchor,
          title,
          selected: selected,
          options: options,
          valueStart: valueStart,
        );
        if (picked != null) onPicked(picked);
      }),
    );
  }
}

/// A [Choice] on a [ProgramLine]: [label] in its column, then the chosen
/// option's name (or the toggle). [title] names the menu; [label] when
/// not given. [quiet] greys the value and [detail] follows it, as a
/// line's do.
class ChoiceLine<T> extends StatelessWidget {
  final String label;
  final String? title;
  final double labelWidth;
  final T? selected;
  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onPicked;
  final bool quiet;
  final String? detail;

  /// At the line's end, in place of its arrow.
  final Widget? trailing;

  /// In the value's place while none is chosen.
  final String prompt;

  /// Whether [detail] is said whole under the toggle, not beside it.
  final bool wraps;

  const ChoiceLine({
    super.key,
    required this.label,
    this.title,
    this.labelWidth = 104,
    required this.selected,
    required this.options,
    required this.onPicked,
    this.quiet = false,
    this.detail,
    this.trailing,
    this.prompt = '',
    this.wraps = false,
  });

  @override
  Widget build(BuildContext context) => Choice<T>(
    title: title ?? label,
    selected: selected,
    options: options,
    onPicked: onPicked,
    valueStart: FlatSection.margin + labelWidth,
    row: (toggle, open) => ProgramLine(
      label: label,
      labelWidth: labelWidth,
      value: options.where((o) => o.$1 == selected).firstOrNull?.$2 ?? prompt,
      quiet: quiet || (selected == null && prompt.isNotEmpty),
      detail: detail,
      wraps: wraps,
      control: toggle,
      trailing: trailing,
      onTap: open,
    ),
  );
}

/// Two or three options side by side in a track, the chosen one filled.
class ChoiceToggle<T> extends StatelessWidget {
  final T? selected;
  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onPicked;

  const ChoiceToggle({
    super.key,
    required this.selected,
    required this.options,
    required this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: t.surfaceHigh, borderRadius: t.brMd),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, label, _) in options)
            Semantics(
              button: true,
              selected: value == selected,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: value == selected ? null : () => onPicked(value),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 32),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: value == selected ? t.primary : null,
                    borderRadius: t.brSm,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: value == selected
                          ? t.weight.heavy
                          : t.weight.bold,
                      color: value == selected ? t.onPrimary : t.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One of [options], picked from a menu that opens under [anchor] (the
/// row tapped), lined up with its value [valueStart] in; null when it's
/// put away (a tap outside, or back). [title] names the menu for screen
/// readers. The menu is always whole on screen: under the row if it fits,
/// else over it, else on the side with more room, as tall as that room,
/// scrolling, with the chosen one in view.
Future<T?> askChoice<T>(
  BuildContext anchor,
  String title, {
  required T? selected,
  required List<ChoiceOption<T>> options,
  double valueStart = FlatSection.margin,
}) {
  final navigator = Navigator.of(anchor);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final box = anchor.findRenderObject()! as RenderBox;
  final rect = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  return navigator.push<T>(
    _ChoiceMenuRoute<T>(
      title: title,
      anchor: rect,
      valueStart: valueStart,
      selected: selected,
      options: options,
      scrim: anchor.tokens.menuScrim,
    ),
  );
}

class _ChoiceMenuRoute<T> extends PopupRoute<T> {
  final String title;
  final Rect anchor;
  final double valueStart;
  final T? selected;
  final List<ChoiceOption<T>> options;
  final Color scrim;

  _ChoiceMenuRoute({
    required this.title,
    required this.anchor,
    required this.valueStart,
    required this.selected,
    required this.options,
    required this.scrim,
  });

  @override
  Color? get barrierColor => scrim;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => title;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final media = MediaQuery.of(context);
    return CustomSingleChildLayout(
      delegate: ChoiceMenuLayout(
        anchor: anchor,
        valueStart: valueStart,
        padding: media.padding,
        keyboard: media.viewInsets.bottom,
      ),
      child: _ChoiceMenu<T>(selected: selected, options: options),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

/// Where the menu goes: under [anchor] if it fits in the safe area (above
/// the keyboard), else over it, else on whichever side has more room with
/// its height held to that room. Across, from the row's value
/// ([valueStart] in), kept inside the safe area's edges.
@visibleForTesting
class ChoiceMenuLayout extends SingleChildLayoutDelegate {
  final Rect anchor;
  final double valueStart;
  final EdgeInsets padding;
  final double keyboard;

  const ChoiceMenuLayout({
    required this.anchor,
    required this.valueStart,
    required this.padding,
    required this.keyboard,
  });

  /// The gap kept between the menu and the safe area's edges.
  static const edge = 8.0;

  /// The narrowest a menu is.
  static const minWidth = 180.0;

  double _top() => padding.top + edge;
  double _bottom(Size size) =>
      size.height - math.max(padding.bottom, keyboard) - edge;
  double _below(Size size) => math.max(0, _bottom(size) - anchor.bottom);
  double _above() => math.max(0, anchor.top - _top());

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final width = math.max(
      0.0,
      size.width - padding.left - padding.right - 2 * edge,
    );
    return BoxConstraints(
      minWidth: math.min(minWidth, width),
      maxWidth: width,
      maxHeight: math.max(_below(size), _above()),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = _below(size);
    final above = _above();
    final h = childSize.height;
    final double y;
    if (h <= below) {
      y = anchor.bottom;
    } else if (h <= above) {
      y = anchor.top - h;
    } else {
      y = below >= above ? anchor.bottom : anchor.top - h;
    }
    final left = padding.left + edge;
    final right = size.width - padding.right - edge;
    final x = math.min(
      math.max(anchor.left + valueStart, left),
      math.max(left, right - childSize.width),
    );
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(ChoiceMenuLayout old) =>
      old.anchor != anchor ||
      old.valueStart != valueStart ||
      old.padding != padding ||
      old.keyboard != keyboard;
}

class _ChoiceMenu<T> extends StatefulWidget {
  final T? selected;
  final List<ChoiceOption<T>> options;

  const _ChoiceMenu({required this.selected, required this.options});

  @override
  State<_ChoiceMenu<T>> createState() => _ChoiceMenuState<T>();
}

class _ChoiceMenuState<T> extends State<_ChoiceMenu<T>> {
  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Held short of its rows, the chosen one is scrolled into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _chosen.currentContext;
      if (row != null && row.mounted) {
        Scrollable.ensureVisible(row, alignment: 0.5);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('choice-menu'),
      decoration: BoxDecoration(
        color: t.panel,
        borderRadius: t.brLg,
        border: Border.all(color: t.hairline),
        boxShadow: [
          BoxShadow(
            color: t.menuShadow,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: t.brLg,
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (value, label, sub) in widget.options)
                    _row(t, value, label, sub),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(ThemeSpec t, T value, String label, String sub) {
    final chosen = value == widget.selected;
    return Material(
      key: chosen ? _chosen : null,
      color: chosen ? t.primary.withValues(alpha: 0.08) : Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.pop(context, value),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: chosen ? t.weight.heavy : t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    if (sub.isNotEmpty)
                      Text(
                        sub,
                        style: TextStyle(
                          fontSize: t.size.small,
                          color: t.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Visibility.maintain(
                visible: chosen,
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
