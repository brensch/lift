/// A bug or a feature request, from the menu: a line saying what is broken
/// or wanted, a few more words and a photo if wanted, and the app's log of the last five minutes (an Apple
/// Watch's with it), sent to the owner.
library;

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/compress_photo.dart';
import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../services/app_logger.dart';
import '../services/grpc_client.dart';
import '../services/toast.dart';
import '../services/user_service.dart';
import '../services/wearable_bridge_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'tickets_screen.dart';

/// The longest line and body the server takes (src/server/user.rs).
const reportTitleChars = 50;
const reportBodyChars = 250;

/// How far back the log sent goes.
const reportLogWindow = Duration(minutes: 5);

const _gitHash = String.fromEnvironment('GIT_HASH', defaultValue: 'dev');

/// The photo picked from the phone's own picker, which needs no permission;
/// null for none.
Future<Uint8List?> _pickPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    requestFullMetadata: false,
  );
  return file?.readAsBytes();
}

class ReportBugScreen extends StatefulWidget {
  const ReportBugScreen({super.key, this.pickPhoto = _pickPhoto});

  final Future<Uint8List?> Function() pickPhoto;

  @override
  State<ReportBugScreen> createState() => _ReportBugScreenState();
}

class _ReportBugScreenState extends State<ReportBugScreen> {
  final _what = TextEditingController();
  final _more = TextEditingController();
  bool _sending = false;

  /// The ticket it became, once it's sent.
  int? _ticket;

  /// Made small already, as it will be sent.
  Uint8List? _photo;
  bool _readingPhoto = false;

  @override
  void initState() {
    super.initState();
    // Send waits for a line saying what it is.
    _what.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _what.dispose();
    _more.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final cs = Theme.of(context).colorScheme;
    setState(() => _readingPhoto = true);
    Uint8List? photo;
    var picked = true;
    try {
      final bytes = await widget.pickPhoto();
      picked = bytes != null;
      if (bytes != null) photo = await compressPhoto(bytes);
    } catch (e) {
      AppLogger.instance.warn('Report', 'photo', {'error': e.toString()});
    }
    if (!mounted) return;
    setState(() {
      _readingPhoto = false;
      _photo = photo ?? _photo;
    });
    if (picked && photo == null) {
      showToast(
        msg: copy.reportBug.photoFailed,
        backgroundColor: cs.error,
        textColor: cs.onError,
      );
    }
  }

  Future<void> _send() async {
    final service = UserServiceWrapper(context.read<GrpcClient>());
    final watch = context.read<WearableBridgeService>();
    final cs = Theme.of(context).colorScheme;
    setState(() => _sending = true);
    try {
      final watchLog = await watch.watchLog();
      final logs = await AppLogger.instance.since(reportLogWindow);
      final ticket = await service.reportBug(
        title: _what.text.trim(),
        body: _more.text.trim(),
        logs: [
          'build $_gitHash',
          logs,
          if (watchLog.isNotEmpty) 'watch\n$watchLog',
        ].join('\n'),
        photo: _photo,
      );
      // The thanks in the form's place: back from there is the list.
      if (mounted) setState(() => _ticket = ticket);
    } catch (e) {
      showToast(
        msg: copy.reportBug.failed.replaceAll('{error}', sayError(e)),
        backgroundColor: cs.error,
        textColor: cs.onError,
      );
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    if (ticket != null) return TicketThanksScreen(ticket: ticket);
    final c = copy.reportBug;
    final photo = _photo;
    final canSend = !_sending && !_readingPhoto && _what.text.trim().isNotEmpty;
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
          if (photo == null)
            OutlinedButton.icon(
              onPressed: _sending || _readingPhoto ? null : _addPhoto,
              icon: _readingPhoto
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(AppIcons.camera),
              label: Text(c.addPhoto),
            )
          else
            Row(
              children: [
                Image.memory(photo, height: 120),
                IconButton(
                  onPressed: _sending
                      ? null
                      : () => setState(() => _photo = null),
                  tooltip: c.removePhoto,
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Text(c.logsNote, style: TextStyle(color: context.tokens.muted)),
        ],
      ),
    );
  }
}
