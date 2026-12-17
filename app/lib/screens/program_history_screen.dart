/// Programme → History: the programmes set before the one in use, newest
/// first, who set each and when. Tapped, one opens, read, with a way back
/// to it.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/utils.dart';
import '../providers/auth_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'program_document_screen.dart';

class ProgramHistoryScreen extends StatefulWidget {
  /// The programme as the page that opens this read it.
  final GetProgramResponse program;

  const ProgramHistoryScreen({super.key, required this.program});

  @override
  State<ProgramHistoryScreen> createState() => _ProgramHistoryScreenState();
}

class _ProgramHistoryScreenState extends State<ProgramHistoryScreen> {
  late GetProgramResponse _program = widget.program;

  /// Who an author is, in words: the app, Schlift, or the assistant's name.
  String _author(String author) {
    final t = copy.program;
    if (author.startsWith('mcp:')) return author.substring(4);
    // A change of someone's that was accepted: them, by name; or the
    // person's own, sent by their assistant.
    if (author.startsWith('person:')) {
      final name = author.substring(7);
      return name == context.read<AuthProvider>().username
          ? t.authorAssistant
          : name;
    }
    return switch (author) {
      'app' => t.authorApp,
      'migration' || 'builtin' || '' => t.authorBuiltin,
      _ => author,
    };
  }

  /// Who set [s] and when: the time too, as several are often set in a
  /// day.
  String _byline(ProgramSummary s) {
    final t = copy.program;
    if (s.id.isEmpty) return t.builtin;
    final at = DateTime.fromMillisecondsSinceEpoch(s.setAtMs.toInt());
    return [
      t.setBy.replaceAll('{author}', _author(s.author)),
      if (s.setAtMs > 0)
        t.setOn
            .replaceAll('{date}', dayDate(at))
            .replaceAll('{time}', TimeOfDay.fromDateTime(at).format(context)),
    ].join(' ');
  }

  Widget _row(ProgramSummary s) {
    final current = s.id == _program.summary.id;
    final by = _byline(s);
    return FlatRow(
      icon: AppIcons.history,
      label: s.name.isEmpty ? copy.program.builtin : s.name,
      subtitle: s.note.isEmpty ? by : '$by\n${s.note}',
      onTap: () async {
        final provider = context.read<WorkoutProvider>();
        final changed = await showProgramDocument(
          context,
          summary: s,
          byline: by,
          json: current ? _program.programJson : null,
          current: current,
        );
        if (!changed) return;
        final read = await provider.getProgram();
        if (mounted) setState(() => _program = read);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = copy.program;
    final tk = context.tokens;
    return Scaffold(
      appBar: AppBar(title: PageTitle(t.historyHeading)),
      body: ListView(
        children: [
          if (_program.history.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                t.historyEmpty,
                style: TextStyle(fontSize: tk.size.body, color: tk.muted),
              ),
            ),
          for (final s in _program.history) _row(s),
        ],
      ),
    );
  }
}
