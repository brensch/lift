/// Report a bug, from the menu: a line saying what went wrong, a few more
/// words if wanted, and the app's log of the last five minutes, sent to the
/// owner.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../services/app_logger.dart';
import '../services/grpc_client.dart';
import '../services/toast.dart';
import '../services/user_service.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';

/// The longest line and body the server takes (src/server/user.rs).
const reportTitleChars = 50;
const reportBodyChars = 250;

/// How far back the log sent goes.
const reportLogWindow = Duration(minutes: 5);

const _gitHash = String.fromEnvironment('GIT_HASH', defaultValue: 'dev');

class ReportBugScreen extends StatefulWidget {
  const ReportBugScreen({super.key});

  @override
  State<ReportBugScreen> createState() => _ReportBugScreenState();
}

class _ReportBugScreenState extends State<ReportBugScreen> {
  final _what = TextEditingController();
  final _more = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    // Send waits for a line saying what went wrong.
    _what.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _what.dispose();
    _more.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final service = UserServiceWrapper(context.read<GrpcClient>());
    final cs = Theme.of(context).colorScheme;
    setState(() => _sending = true);
    try {
      final logs = await AppLogger.instance.since(reportLogWindow);
      await service.reportBug(
        title: _what.text.trim(),
        body: _more.text.trim(),
        logs: 'build $_gitHash\n$logs',
      );
      showToast(
        msg: copy.reportBug.sent,
        backgroundColor: cs.inverseSurface,
        textColor: cs.onInverseSurface,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      showToast(
        msg: copy.reportBug.failed.replaceAll('{error}', cleanErrorMessage(e)),
        backgroundColor: cs.error,
        textColor: cs.onError,
      );
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.reportBug;
    final canSend = !_sending && _what.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FilledButton(
            onPressed: canSend ? _send : null,
            child: Text(c.send),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _what,
            autofocus: true,
            maxLength: reportTitleChars,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: c.whatLabel,
              hintText: c.whatHint,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _more,
            minLines: 4,
            maxLines: 8,
            maxLength: reportBodyChars,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: c.moreLabel,
              hintText: c.moreHint,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          Text(c.logsNote, style: TextStyle(color: context.tokens.muted)),
        ],
      ),
    );
  }
}
