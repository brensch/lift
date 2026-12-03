/// One workout in a list, compact: a drag handle or a tick box (when it
/// has one), the name (and, when asked, its lifts on one line under it,
/// and a note under those), any actions, and an info button that drops down
/// what's in it — so a whole library fits on screen until you want detail. Onboarding's pick and Home's Manage sheet
/// are the same rows.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';

class TemplateRow extends StatefulWidget {
  final String name;
  final String blurb;
  final List<String> exercises;

  /// Ticked or not; null for no tick box.
  final bool? selected;

  /// The user's own (cloned or made): marked as such.
  final bool personal;

  final VoidCallback? onTap;

  /// Between the name and the chevron.
  final List<Widget> actions;

  /// The lifts on one line under the name.
  final bool showLifts;

  /// Before everything (a drag handle).
  final Widget? leading;

  /// Has the chevron that drops down what's in it.
  final bool expandable;

  /// A muted line under the name and lifts; none when empty.
  final String note;

  /// Room at the row's sides, inside its line: the page's margin for a row
  /// whose line runs edge to edge.
  final double inset;

  const TemplateRow({
    super.key,
    required this.name,
    required this.exercises,
    this.blurb = '',
    this.selected,
    this.personal = false,
    this.onTap,
    this.actions = const [],
    this.showLifts = false,
    this.leading,
    this.expandable = true,
    this.note = '',
    this.inset = 2,
  });

  @override
  State<TemplateRow> createState() => _TemplateRowState();
}

class _TemplateRowState extends State<TemplateRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selected = widget.selected;
    final names = widget.exercises.map(exerciseName).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: widget.onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: widget.inset > 2
                      ? context.tokens.hairline
                      : cs.outline.withValues(alpha: 0.3),
                ),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              widget.inset,
              0,
              widget.inset > 2 ? widget.inset - 8 : 0,
              0,
            ),
            child: Row(
              children: [
                ?widget.leading,
                if (selected != null) ...[
                  SelectBox(selected: selected),
                  const SizedBox(width: 12),
                ],
                if (widget.personal) ...[
                  Icon(AppIcons.copy, size: 16, color: cs.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.name,
                          style: TextStyle(
                            fontSize: context.tokens.size.bodyLg,
                            fontWeight: selected ?? true
                                ? context.tokens.weight.heavy
                                : context.tokens.weight.bold,
                          ),
                        ),
                        if (widget.showLifts)
                          Text(
                            names,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.tokens.size.small,
                              color: context.tokens.muted,
                            ),
                          ),
                        if (widget.note.isNotEmpty)
                          Text(
                            widget.note,
                            style: TextStyle(
                              fontSize: context.tokens.size.small,
                              fontStyle: FontStyle.italic,
                              color: context.tokens.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                ...widget.actions,
                if (widget.expandable)
                  IconButton(
                    onPressed: () => setState(() => _open = !_open),
                    // What's in it: lit while it shows.
                    icon: const Icon(AppIcons.info),
                    color: _open
                        ? cs.primary
                        : cs.onSurface.withValues(alpha: 0.6),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ),
        if (_open && widget.expandable)
          // Lined up with the name, and its own line under it like a row's.
          Container(
            decoration: widget.inset > 2
                ? BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: context.tokens.hairline),
                    ),
                  )
                : null,
            padding: EdgeInsets.fromLTRB(
              (selected != null ? 34 : 0) + widget.inset,
              8,
              widget.inset > 2 ? widget.inset : 12,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.blurb.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      widget.blurb,
                      style: TextStyle(
                        fontSize: context.tokens.size.small,
                        color: cs.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                Text(
                  names,
                  style: TextStyle(
                    fontSize: context.tokens.size.small,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A square tick box for multi-select lists. Deliberately not a circle, which
/// reads as a radio button (pick one) when the user can pick many.
class SelectBox extends StatelessWidget {
  final bool selected;

  const SelectBox({super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: selected ? cs.primary : Colors.transparent,
        borderRadius: context.tokens.brXs,
        border: Border.all(
          color: selected ? cs.primary : cs.outline,
          width: 1.5,
        ),
      ),
      child: selected
          ? Icon(AppIcons.check, size: 16, color: cs.onPrimary)
          : null,
    );
  }
}

/// Marks a workout as the user's own: on the home card.
class PersonalTag extends StatelessWidget {
  const PersonalTag({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.copy, size: 13, color: cs.primary),
          const SizedBox(width: 4),
          Text(
            copy.library.personal,
            style: TextStyle(
              fontSize: context.tokens.size.small,
              fontWeight: context.tokens.weight.heavy,
              color: cs.primary,
            ),
          ),
        ],
      ),
    );
  }
}
