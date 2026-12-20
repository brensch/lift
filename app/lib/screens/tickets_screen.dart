/// Bug/feature, from the menu: a row to send another, then everything this
/// person sent, each a ticket with a number that opens on what was said
/// back; and the thanks after sending one.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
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
  const TicketsScreen({super.key, this.loaded, this.open});

  final List<Ticket>? loaded;

  /// The number of the ticket to open on, from its notification.
  final int? open;

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  late List<Ticket>? _tickets = widget.loaded;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (_tickets == null) unawaited(_first());
  }

  Future<void> _first() async {
    await _load();
    final open = widget.open;
    final found = _tickets?.where((t) => t.id.toInt() == open).firstOrNull;
    if (found != null && mounted) _openTicket(found);
  }

  Future<void> _load() async {
    try {
      final tickets = await _read(context);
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

  void _openTicket(Ticket t) =>
      unawaited(context.push('/report-bug/ticket', extra: t));

  Future<void> _new() async {
    await context.push('/report-bug/new');
    if (mounted) await _load();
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
            FlatRow(icon: AppIcons.add, label: c.newTicket, onTap: _new),
            if (tickets != null && tickets.isNotEmpty) FlatHeading(c.yours),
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

/// One ticket: what they said, then what was said back.
class TicketScreen extends StatelessWidget {
  const TicketScreen({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final c = copy.reportBug;
    final t = context.tokens;
    Widget said(String text, {bool muted = false}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.bodyLg,
          color: muted ? t.muted : t.text,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(c.ticket.replaceAll('{id}', '${ticket.id}')),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FlatRow(label: ticket.title, subtitle: ticketAbout(ticket)),
          if (ticket.body.isNotEmpty || ticket.hasPhoto) ...[
            FlatHeading(c.youSaid),
            if (ticket.body.isNotEmpty) said(ticket.body),
            if (ticket.hasPhoto) said(c.hasPhoto, muted: true),
          ],
          for (final reply in ticket.replies) ...[
            FlatHeading(c.iSaid.replaceAll('{date}', _day(reply.atMs.toInt()))),
            said(reply.body),
          ],
          if (ticket.replies.isEmpty && ticket.closedAtMs == 0)
            said(c.noReply, muted: true),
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
