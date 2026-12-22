import 'package:material_ui/material_ui.dart';

import '../../theme/theme_spec.dart';

/// The shell every pickable chip shares, Home's workouts and History's
/// filters alike: a panel framed in the outline, tinted and framed in the
/// primary colour when [selected].
class ChipShell extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final List<Widget> children;

  /// The whole chip's colour, selected or not (a partner's); framed in
  /// the app's colour when selected, as every chip is.
  final Color? fill;

  /// Room inside the frame; a chip led by a marker sits closer to its
  /// left edge.
  final EdgeInsetsGeometry padding;

  const ChipShell({
    super.key,
    required this.selected,
    required this.onTap,
    required this.children,
    this.fill,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fill = this.fill;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: padding,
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
      ),
    );
  }
}
