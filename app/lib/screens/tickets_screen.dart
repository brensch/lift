/// Bug/feature, from the menu: a row to send another, then everything this
/// person sent, each a ticket with a number that opens on what was said
/// back; and the thanks after sending one.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/busy.dart';
import '../logic/utils.dart';
import '../services/grpc_client.dart';
import '../services/user_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'open_loaded.dart';

Future<List<Ticket>> _read(BuildContext context) =>
    UserServiceWrapper(context.read<GrpcClient>()).myTickets();

/// Open the tickets loaded ([openLoaded]); a slow server opens the page
/// reading them, as New needs none of them.
Future<void> openTickets(BuildContext context) => openLoaded(
  context,
  '/report-bug',
  () => _read(context).timeout(const Duration(milliseconds: 700)),
);

/// A ticket as its page opens: with its photo, if it was read in time.
typedef TicketLoaded = ({Ticket ticket, Uint8List? photo});

Future<Uint8List> _readPhoto(BuildContext context, Ticket t) =>
    UserServiceWrapper(context.read<GrpcClient>()).myTicketPhoto(t.id.toInt());

String _day(int atMs) => dayDate(DateTime.fromMillisecondsSinceEpoch(atMs));

/// "#12 · Dec 19 · Open".
String ticketAbout(Ticket t) {
  final c = copy.reportBug;
  return c.about
      .replaceAll('{id}', '${t.id}')
      .replaceAll('{date}', _day(t.createdAtMs.toInt()))
      .replaceAll(
        '{state}',
        t.closedAtMs > 0
            ? c.closed
            : t.replies.isNotEmpty
            ? c.answered
            : c.open,
      );
}

class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key, this.loaded, this.open, this.read = _read});

  final List<Ticket>? loaded;

  final Future<List<Ticket>> Function(BuildContext) read;

  /// The number of the ticket to open on, from its notification.
  final int? open;

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  late List<Ticket>? _tickets = widget.loaded;
  bool _failed = false;

  /// The read under way, which a second ask waits for rather than sending
  /// its own.
  Future<void>? _reading;

  /// In view: on top, not under a ticket, the form or another list.
  bool? _inView;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    if (_tickets == null) unawaited(_first());
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_inView ?? false) unawaited(_load());
      },
    );
  }

  /// Back in view, whatever was over it: read again, as a ticket may have
  /// been answered or sent meanwhile.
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
    final open = widget.open;
    final found = _tickets?.where((t) => t.id.toInt() == open).firstOrNull;
    if (found != null && mounted) await _openTicket(found);
  }

  Future<void> _load() =>
      _reading ??= _readAgain().whenComplete(() => _reading = null);

  Future<void> _readAgain() async {
    try {
      final tickets = await widget.read(context);
      if (mounted) {
        setState(() {
          _tickets = tickets;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _openTicket(Ticket t) async {
    Uint8List? photo;
    if (t.hasPhoto) {
      try {
        photo = await Busy.during(
          _readPhoto(context, t).timeout(const Duration(milliseconds: 700)),
        );
      } catch (_) {
        // The page reads it itself.
      }
    }
    if (!mounted) return;
    await context.push('/report-bug/ticket', extra: (ticket: t, photo: photo));
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.reportBug;
    final t = context.tokens;
    final tickets = _tickets;
    final String? note = _failed
        ? c.loadFailed
        : tickets != null && tickets.isEmpty
        ? c.none
        : null;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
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
                label: c.newTicket,
                trailing: Icon(AppIcons.add, color: t.muted),
                chevron: false,
                onTap: () => unawaited(context.push('/report-bug/new')),
              ),
            ),
            for (final ticket in tickets ?? const <Ticket>[])
              FlatRow(
                icon: ticket.closedAtMs > 0
                    ? AppIcons.checkCircle
                    : AppIcons.circle,
                label: ticket.title,
                subtitle: ticketAbout(ticket),
                onTap: () => _openTicket(ticket),
              ),
            if (tickets == null && !_failed)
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

/// One ticket: what they said and the photo, then what was said back.
class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.loaded});

  final TicketLoaded loaded;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  late Uint8List? _photo = widget.loaded.photo;
  bool _photoFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.loaded.ticket.hasPhoto && _photo == null) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final photo = await _readPhoto(context, widget.loaded.ticket);
      if (mounted) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _photoFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.reportBug;
    final t = context.tokens;
    final ticket = widget.loaded.ticket;
    final photo = _photo;
    final body = TextStyle(fontSize: t.size.bodyLg, color: t.text);
    final quiet = TextStyle(fontSize: t.size.small, color: t.muted);
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(c.ticket.replaceAll('{id}', '${ticket.id}')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            ticket.title,
            style: TextStyle(
              fontSize: t.size.titleLg,
              fontWeight: t.weight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(ticketAbout(ticket), style: quiet),
          if (ticket.body.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(ticket.body, style: body),
          ],
          if (ticket.hasPhoto) ...[
            const SizedBox(height: 16),
            if (photo != null)
              ClipRRect(borderRadius: t.brMd, child: Image.memory(photo))
            else if (_photoFailed)
              Text(c.photoNotLoaded, style: quiet)
            else
              const Center(child: CircularProgressIndicator()),
          ],
          for (final reply in ticket.replies) ...[
            const SizedBox(height: 24),
            Text(
              c.iSaid.replaceAll('{date}', _day(reply.atMs.toInt())),
              style: quiet,
            ),
            const SizedBox(height: 4),
            Text(reply.body, style: body),
          ],
          if (ticket.replies.isEmpty && ticket.closedAtMs == 0) ...[
            const SizedBox(height: 24),
            Text(c.noReply, style: quiet),
          ],
        ],
      ),
    );
  }
}

/// After sending one: thanks, and its number.
class TicketThanksScreen extends StatelessWidget {
  const TicketThanksScreen({super.key, required this.ticket});

  /// 0 when the server didn't say (one from before tickets).
  final int ticket;

  @override
  Widget build(BuildContext context) {
    final c = copy.reportBug;
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(
          ticket > 0 ? c.ticket.replaceAll('{id}', '$ticket') : c.title,
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(c.done),
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            c.thanks,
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
