/// What a person sent the owner (tickets, quotes): a row to send another,
/// then each with where it's at; and the thanks after sending one.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// The page of them. It reads them again whenever it comes back into view,
/// as one may have been answered or sent meanwhile.
class SentList<T> extends StatefulWidget {
  const SentList({
    super.key,
    required this.title,
    required this.newLabel,
    required this.none,
    required this.loadFailed,
    required this.loaded,
    required this.read,
    required this.onNew,
    required this.row,
    this.onFirstRead,
  });

  final String title;
  final String newLabel;

  /// Said with nothing sent yet.
  final String none;
  final String loadFailed;

  /// Read already, before the page opened; null has the page read them.
  final List<T>? loaded;
  final Future<List<T>> Function(BuildContext) read;
  final VoidCallback onNew;
  final Widget Function(T) row;

  /// Once the page has read them itself the first time.
  final Future<void> Function(List<T>)? onFirstRead;

  @override
  State<SentList<T>> createState() => _SentListState<T>();
}

class _SentListState<T> extends State<SentList<T>> {
  late List<T>? _sent = widget.loaded;
  bool _failed = false;

  /// The read under way, which a second ask waits for rather than sending
  /// its own.
  Future<void>? _reading;

  /// In view: on top, not under another page.
  bool? _inView;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    if (_sent == null) unawaited(_first());
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_inView ?? false) unawaited(_load());
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inView = ModalRoute.isCurrentOf(context) ?? true;
    if (inView && _inView == false) unawaited(_load());
    _inView = inView;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _first() async {
    await _load();
    final sent = _sent;
    if (sent != null && mounted) await widget.onFirstRead?.call(sent);
  }

  Future<void> _load() =>
      _reading ??= _readAgain().whenComplete(() => _reading = null);

  Future<void> _readAgain() async {
    try {
      final sent = await widget.read(context);
      if (mounted) {
        setState(() {
          _sent = sent;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sent = _sent;
    final String? note = _failed
        ? widget.loadFailed
        : sent != null && sent.isEmpty
        ? widget.none
        : null;
    return Scaffold(
      appBar: AppBar(title: PageTitle(widget.title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.hairline)),
              ),
              child: FlatRow(
                label: widget.newLabel,
                trailing: Icon(AppIcons.add, color: t.muted),
                chevron: false,
                onTap: widget.onNew,
              ),
            ),
            for (final one in sent ?? <T>[]) widget.row(one),
            if (sent == null && !_failed)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(note, style: TextStyle(color: t.muted)),
              ),
          ],
        ),
      ),
    );
  }
}

/// The thanks after sending one, in the form's place.
class SentThanks extends StatelessWidget {
  const SentThanks({
    super.key,
    required this.title,
    required this.thanks,
    required this.done,
  });

  final String title;
  final String thanks;
  final String done;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: PageTitle(title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(done),
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            thanks,
            style: TextStyle(
              fontSize: t.size.titleLg,
              fontWeight: t.weight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
