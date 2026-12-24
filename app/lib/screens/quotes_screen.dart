/// The motivational quotes this person suggested and what became of each,
/// from the Motivation pop-up; and the page to suggest one.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pbenum.dart' show AppMoment;
import '../gen/workout/v1/workout.pb.dart';
import '../logic/say_error.dart';
import '../logic/utils.dart';
import '../services/achievements_won.dart';
import '../services/grpc_client.dart';
import '../services/toast.dart';
import '../services/user_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/sent_list.dart';
import 'open_loaded.dart';

/// The longest the server takes.
const quoteChars = 200;

/// Seeing that one was accepted wins an achievement.
Future<List<Quote>> _read(BuildContext context) async {
  final won = context.read<AchievementsWon?>();
  final quotes = await UserServiceWrapper(
    context.read<GrpcClient>(),
  ).myQuotes();
  if (quotes.any((q) => q.status == QuoteStatus.QUOTE_STATUS_ACCEPTED)) {
    won?.did(AppMoment.APP_MOMENT_SAW_QUOTE_ACCEPTED);
  }
  return quotes;
}

/// Open the quotes loaded ([openLoaded]); a slow server opens the page
/// reading them, as New needs none of them.
Future<void> openQuotes(BuildContext context) => openLoaded(
  context,
  '/quotes',
  () => _read(context).timeout(const Duration(milliseconds: 700)),
);

/// "Dec 19 · It's in".
String quoteAbout(Quote q) {
  final c = copy.quotes;
  final state = switch (q.status) {
    QuoteStatus.QUOTE_STATUS_ACCEPTED => c.accepted,
    QuoteStatus.QUOTE_STATUS_DECLINED => c.declined,
    _ => c.waiting,
  };
  // The app's own have no day.
  if (q.createdAtMs == 0) return state;
  return c.about
      .replaceAll(
        '{date}',
        dayDate(DateTime.fromMillisecondsSinceEpoch(q.createdAtMs.toInt())),
      )
      .replaceAll('{state}', state);
}

class QuotesScreen extends StatelessWidget {
  const QuotesScreen({super.key, this.loaded, this.read = _read});

  final List<Quote>? loaded;
  final Future<List<Quote>> Function(BuildContext) read;

  @override
  Widget build(BuildContext context) {
    final c = copy.quotes;
    return SentList<Quote>(
      title: c.title,
      newLabel: c.newQuote,
      none: c.none,
      loadFailed: c.loadFailed,
      loaded: loaded,
      read: read,
      onNew: () => unawaited(context.push('/quotes/new')),
      row: (quote) => FlatRow(
        icon: switch (quote.status) {
          QuoteStatus.QUOTE_STATUS_ACCEPTED => AppIcons.checkCircle,
          QuoteStatus.QUOTE_STATUS_DECLINED => AppIcons.close,
          _ => AppIcons.circle,
        },
        label: quote.text,
        subtitle: quoteAbout(quote),
      ),
    );
  }
}

class SuggestQuoteScreen extends StatefulWidget {
  const SuggestQuoteScreen({super.key});

  @override
  State<SuggestQuoteScreen> createState() => _SuggestQuoteScreenState();
}

class _SuggestQuoteScreenState extends State<SuggestQuoteScreen> {
  final _text = TextEditingController();
  bool _sending = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final service = UserServiceWrapper(context.read<GrpcClient>());
    final cs = Theme.of(context).colorScheme;
    setState(() => _sending = true);
    try {
      await service.suggestQuote(_text.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      showToast(
        msg: copy.quotes.failed.replaceAll('{error}', sayError(e)),
        backgroundColor: cs.error,
        textColor: cs.onError,
      );
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.quotes;
    if (_sent) {
      return SentThanks(title: c.newTitle, thanks: c.thanks, done: c.done);
    }
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.newTitle)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FilledButton(
            onPressed: _sending || _text.text.trim().isEmpty ? null : _send,
            child: Text(c.send),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            maxLength: quoteChars,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: c.label,
              hintText: c.hint,
              hintMaxLines: 3,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          Text(c.note, style: TextStyle(color: context.tokens.muted)),
        ],
      ),
    );
  }
}
