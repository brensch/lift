/// What this workout has changed from now on, over End workout: one row that
/// opens to each change, with a button that makes it just today's.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import 'common/flat.dart';

class KeptRow extends StatefulWidget {
  const KeptRow({super.key});

  @override
  State<KeptRow> createState() => _KeptRowState();
}

class _KeptRowState extends State<KeptRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final c = copy.keep;
    // Under the words where big text leaves none for them beside it.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlatRow(
          icon: AppIcons.check,
          label: c.listTitle,
          subtitle: _open ? null : wp.kept.map((k) => k.words).join(' '),
          chevron: false,
          onTap: () => setState(() => _open = !_open),
        ),
        if (_open)
          for (final change in wp.kept) ...[
            FlatRow(
              label: change.words,
              chevron: false,
              trailing: stacked ? null : _back(wp, change),
            ),
            if (stacked)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _back(wp, change),
              ),
          ],
      ],
    );
  }

  /// Makes [change] just today's. Which one is said with it: the rows'
  /// buttons are alike.
  Widget _back(WorkoutProvider wp, KeptChange change) => Semantics(
    button: true,
    label: '${copy.keep.today}: ${change.words}',
    excludeSemantics: true,
    onTap: () => unawaited(wp.undoKept(change)),
    child: OutlinedButton(
      onPressed: () => unawaited(wp.undoKept(change)),
      child: Text(copy.keep.today),
    ),
  );
}
