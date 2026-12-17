import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/grpc_client.dart';
import '../services/push_service.dart';
import '../services/toast.dart';
import '../providers/workout_provider.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/exercises.dart';
import '../logic/set_labels.dart';
import '../providers/settings_provider.dart';
import '../providers/multiplayer_provider.dart';
import '../theme/app_theme.dart';
import 'common/flat.dart';
import 'dialogs/confirm_dialog.dart';
import '../theme/theme_spec.dart';
import '../logic/session_state.dart';
import 'participant_ticker.dart';
import 'seconds_builder.dart';
import 'user_square.dart';
import '../theme/app_icons.dart';
import '../logic/clock.dart';

String _shareUrl(String inviteToken) =>
    'https://schlift.com/?join=$inviteToken';

class MultiplayerModal extends StatefulWidget {
  const MultiplayerModal({super.key});

  @override
  State<MultiplayerModal> createState() => _MultiplayerModalState();
}

class _MultiplayerModalState extends State<MultiplayerModal> {
  bool _isScanning = false;
  String? _joiningPartnerId;

  /// The workouts suggested from here, "friend/workout": ticked.
  final _sent = <String>{};

  @override
  void initState() {
    super.initState();
    // Populate the friends list for quick re-pairing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MultiplayerProvider>().loadTrainingPartners();
    });
  }

  void _handleScan(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      _joinViaScan(raw);
      return;
    }
  }

  Future<void> _joinViaScan(String scanned) async {
    if (!mounted) return;
    setState(() => _isScanning = false);
    // The QR holds the invite link; joinViaInvite pulls the token out of it.
    // Joined, the page stays: the session fills in under the card.
    await context.read<MultiplayerProvider>().joinViaInvite(scanned);
  }

  Future<void> _shareInvite(String inviteToken) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: copy.multiplayer.shareText.replaceAll(
            '{url}',
            _shareUrl(inviteToken),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error sharing: $e');
    }
  }

  /// Your code, big, for a friend to scan.
  Future<void> _showCode(String inviteToken) {
    return showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(copy.multiplayer.yourCode),
        content: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: dialog.tokens.lightBackdrop,
            borderRadius: dialog.tokens.brMd,
          ),
          child: SizedBox.square(
            dimension: 240,
            child: QrImageView(
              data: _shareUrl(inviteToken),
              version: QrVersions.auto,
              padding: EdgeInsets.zero,
            ),
          ),
        ),
      ),
    );
  }

  /// Be told, or not, when [p] starts training: the bell flips at once.
  Future<void> _toggleStartAlert(TrainingPartner p) async {
    final on = !MultiplayerProvider.toldOfStart(p);
    final mp = context.read<MultiplayerProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (on) unawaited(PushService.register(context.read<GrpcClient>()));
    final error = await mp.setStartAlert(p.user.id, on);
    // The switch says it: only a failure is told.
    if (error == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  Future<void> _askPartner(String partnerUserId) async {
    setState(() => _joiningPartnerId = partnerUserId);
    final mp = context.read<MultiplayerProvider>();
    final error = await mp.requestJoinPartner(partnerUserId);
    if (!mounted) return;
    setState(() => _joiningPartnerId = null);
    // Asked, the button says it's waiting: only a failure is told.
    if (error == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  String _relativeDay(int atMs) {
    if (atMs <= 0) return copy.multiplayer.recently;
    final then = DateTime.fromMillisecondsSinceEpoch(atMs);
    final days = Clock.now().difference(then).inDays;
    if (days <= 0) return copy.multiplayer.today;
    if (days == 1) return copy.multiplayer.yesterday;
    if (days < 7) return copy.multiplayer.daysAgo.replaceAll('{n}', '$days');
    if (days < 30) {
      return copy.multiplayer.weeksAgo.replaceAll(
        '{n}',
        '${(days / 7).floor()}',
      );
    }
    return copy.multiplayer.monthsAgo.replaceAll(
      '{n}',
      '${(days / 30).floor()}',
    );
  }

  /// Who's currently in your session, with their live status. Hidden when you're
  /// training solo.
  Widget _currentSession(MultiplayerProvider mp, ColorScheme cs) {
    final participants = mp.participants;
    if (participants.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FlatHeading(copy.multiplayer.inSession),
        // Full-width rows: their emoji on their colour, name, stage. The
        // heading's own line is the one over the first row, and the last
        // row's is the one the next heading sits on: no second line, no gap.
        _Rows(
          topLine: false,
          children: [
            for (final p in participants)
              // Its stage turns over when their rest runs out.
              SecondsBuilder(
                origins: stageOrigins(
                  p.hasStateSnapshot() ? p.stateSnapshot : null,
                ),
                builder: (_, nowMs) {
                  final status = describeParticipantStatus(
                    p,
                    tokens: context.tokens,
                    nowMs: nowMs,
                  );
                  final set = status.proposedSet;
                  final unit = context.watch<SettingsProvider>().weightUnit;
                  return _SessionRow(
                    // Their settings, as from the gym bros below.
                    onTap: () => _friendPanel(p.user.id),
                    user: p.user,
                    name: participantDisplayName(p),
                    // The workout they are doing, when they have started one.
                    workout: p.hasActiveWorkout() ? p.activeWorkout.name : '',
                    // What they are on, when they are on something.
                    doing: set == null
                        ? null
                        : '${exerciseName(set.exercise)} · '
                              '${setTextFor(set, unit)}',
                    stage: status.stateLabel,
                    stageColor: status.stateColor,
                  );
                },
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.error,
              side: BorderSide(color: cs.error),
            ),
            onPressed: _leave,
            icon: const Icon(AppIcons.logout),
            label: Text(copy.multiplayer.leave),
          ),
        ),
      ],
    );
  }

  /// Asked first: leaving the session, your workout carries on solo.
  Future<void> _leave() async {
    final c = copy.multiplayer;
    final mp = context.read<MultiplayerProvider>();
    final yes = await confirmDialog(
      context,
      title: c.leaveTitle,
      body: c.leaveBody,
      confirm: c.leaveConfirm,
      cancel: c.leaveCancel,
      destructive: true,
    );
    if (!yes) return;
    final error = await mp.leaveSession();
    if (error != null) showToast(msg: error);
  }

  /// The friends section — people you've trained with (minus whoever is already
  /// in your session). Always shown (with a hint when empty) so it's a
  /// first-class part of the screen, not a footnote.
  Widget _friends(List<TrainingPartner> partners, ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FlatHeading(copy.multiplayer.friends),
        if (partners.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: context.tokens.hairline),
              ),
            ),
            child: Text(
              copy.multiplayer.friendsEmpty,
              style: TextStyle(
                fontSize: context.tokens.size.small,
                height: 1.4,
                fontWeight: context.tokens.weight.bold,
                color: cs.tertiary,
              ),
            ),
          )
        else
          _Rows(
            topLine: false,
            children: [for (final p in partners) _friendRow(p)],
          ),
      ],
    );
  }

  /// A friend: their emoji on their colour, their name (any length: it
  /// wraps to a second line, then ellipses), the button that asks them to train, and the way into
  /// their panel, where everything else is.
  Widget _friendRow(TrainingPartner p) {
    final t = context.tokens;
    return InkWell(
      onTap: () => _friendPanel(p.user.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            UserSquare(user: p.user, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                p.user.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: t.size.bodyLg,
                  fontWeight: t.weight.bold,
                  height: 1.2,
                  color: t.text,
                ),
              ),
            ),
            const SizedBox(width: 12),
            _askButton(p),
            const SizedBox(width: 4),
            Icon(AppIcons.forward, size: 20, color: t.muted),
          ],
        ),
      ),
    );
  }

  /// A friend's panel: who they are, what you've done together, and all
  /// you can do with them: ask them to train, hear when they start, let
  /// them suggest workouts, send them one of yours, or remove them.
  Future<void> _friendPanel(String userId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.sheetColor(context),
      builder: (sheet) {
        final t = sheet.tokens;
        final cs = Theme.of(sheet).colorScheme;
        final c = copy.multiplayer;
        final mp = sheet.watch<MultiplayerProvider>();
        final p = mp.trainingPartners
            .where((p) => p.user.id == userId)
            .firstOrNull;
        if (p == null) return const SizedBox.shrink();
        final mine = sheet.watch<WorkoutProvider>().home?.templates ?? const [];
        final pending = mp.isAskPending(p.user.id);
        // Training with you now: nothing to ask them.
        final together = mp.participants.any((m) => m.user.id == userId);
        final told = MultiplayerProvider.toldOfStart(p);
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.85,
            ),
            child: SheetScroll(
              top: Center(child: AppTheme.sheetHandle(sheet)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Row(
                      children: [
                        UserSquare(user: p.user, size: 64),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            p.user.name,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: t.size.titleLg,
                              fontWeight: t.weight.heavy,
                              height: 1.15,
                              color: t.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FlatMetricGrid(
                    columns: 2,
                    topLine: true,
                    // Straight onto the switches (no ask button), theirs
                    // is the line: not two.
                    bottomLine: !together,
                    metrics: [
                      (c.friendSessions, '${p.sessionsTogether}', null),
                      (
                        c.friendLast,
                        _relativeDay(p.lastTrainedAtMs.toInt()),
                        null,
                      ),
                    ],
                  ),
                  if (!together)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: FilledButton.icon(
                        onPressed: pending
                            ? null
                            : () => _askPartner(p.user.id),
                        icon: const Icon(AppIcons.multiplayer),
                        label: Text(pending ? c.pending : c.friendAsk),
                      ),
                    ),
                  _SwitchRow(
                    icon: told ? AppIcons.notifyOn : AppIcons.notifyOff,
                    label: c.friendNotify,
                    value: told,
                    onChanged: (_) => _toggleStartAlert(p),
                  ),
                  _SwitchRow(
                    icon: AppIcons.edit,
                    label: copy.suggestions.canSuggest,
                    body: copy.suggestions.canSuggestBody,
                    value: p.canSuggestToMe,
                    onChanged: (allowed) =>
                        mp.setCanSuggest(p.user.id, allowed),
                  ),
                  if (p.letsMeSuggest && mine.isNotEmpty) ...[
                    FlatHeading(copy.suggestions.suggestWorkout),
                    // Sent, a row's arrow turns to a tick: only a
                    // failure is told.
                    StatefulBuilder(
                      builder: (sheet, setSheet) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final template in mine)
                            FlatRow(
                              icon: AppIcons.workout,
                              label: template.name,
                              trailing: Icon(
                                _sent.contains('${p.user.id}/${template.id}')
                                    ? AppIcons.check
                                    : AppIcons.share,
                                color: t.muted,
                              ),
                              onTap: () async {
                                final error = await mp.suggestWorkout(
                                  p.user.id,
                                  template.id,
                                );
                                if (error != null) {
                                  showToast(msg: error);
                                } else if (sheet.mounted) {
                                  setSheet(
                                    () => _sent.add(
                                      '${p.user.id}/${template.id}',
                                    ),
                                  );
                                }
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: cs.error,
                        side: BorderSide(color: cs.error),
                      ),
                      onPressed: () => _removeFriend(sheet, p),
                      icon: const Icon(AppIcons.delete),
                      label: Text(c.removeFriend),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Asked first: removing [p] can't be taken back except by training
  /// together again.
  Future<void> _removeFriend(BuildContext sheet, TrainingPartner p) async {
    final c = copy.multiplayer;
    final mp = context.read<MultiplayerProvider>();
    final yes = await confirmDialog(
      sheet,
      title: c.removeTitle.replaceAll('{name}', p.user.name),
      body: c.removeBody,
      confirm: c.removeConfirm,
      cancel: c.removeCancel,
      destructive: true,
    );
    if (!yes || !sheet.mounted) return;
    Navigator.of(sheet).pop();
    final error = await mp.removeFriend(p.user.id);
    // They leave the list: only a failure is told.
    if (error != null) showToast(msg: error);
  }

  /// Ask [p] to train: a paper plane on a soft round of the accent. While
  /// asking, a spinner; asked and not yet answered, a grey round with a
  /// clock, and it can't be asked again until that request has run out.
  Widget _askButton(TrainingPartner p) {
    final t = context.tokens;
    final asking = _joiningPartnerId == p.user.id;
    final pending = context.watch<MultiplayerProvider>().isAskPending(
      p.user.id,
    );
    final waiting = asking || pending;
    return Tooltip(
      message: pending ? copy.multiplayer.pending : copy.multiplayer.ask,
      // Just the icon: no disc behind it.
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: waiting ? null : () => _askPartner(p.user.id),
          child: SizedBox.square(
            dimension: 40,
            child: asking
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    pending ? AppIcons.clock : AppIcons.send,
                    size: 22,
                    color: pending ? t.muted : t.primary,
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mp = context.watch<MultiplayerProvider>();
    final cs = Theme.of(context).colorScheme;
    final inviteToken = mp.myInviteToken;
    // Don't offer to invite someone who's already in the session.
    final sessionMemberIds = mp.participants.map((p) => p.user.id).toSet();
    final invitablePartners = mp.trainingPartners
        .where((p) => !sessionMemberIds.contains(p.user.id))
        .toList();

    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.multiplayer.title)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            if (_isScanning)
              _scanner(cs)
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: _together(inviteToken),
              ),
            _currentSession(mp, cs),
            _friends(invitablePartners, cs),
          ],
        ),
      ),
    );
  }

  /// The camera, looking for a friend's code.
  Widget _scanner(ColorScheme cs) {
    final t = context.tokens;
    return Column(
      children: [
        SizedBox(height: 320, child: MobileScanner(onDetect: _handleScan)),
        const SizedBox(height: 14),
        Text(
          copy.multiplayer.scanPrompt,
          style: TextStyle(
            fontSize: t.size.body,
            fontWeight: t.weight.bold,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => setState(() => _isScanning = false),
          child: Text(copy.multiplayer.scanCancel),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// The card at the top: your code (tapped, it shows big for a friend to
  /// scan), Scan theirs, or share your link.
  Widget _together(String? inviteToken) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: t.primary, borderRadius: t.brLg),
      child: Row(
        children: [
          Tooltip(
            message: copy.multiplayer.yourCode,
            child: InkWell(
              onTap: inviteToken == null ? null : () => _showCode(inviteToken),
              borderRadius: t.brMd,
              child: Container(
                width: 120,
                height: 120,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: t.lightBackdrop,
                  borderRadius: t.brMd,
                ),
                child: inviteToken == null
                    ? Center(
                        child:
                            context
                                .read<MultiplayerProvider>()
                                .inviteTokenFailed
                            ? TextButton(
                                onPressed: () => unawaited(
                                  context
                                      .read<MultiplayerProvider>()
                                      .retryInviteToken(),
                                ),
                                child: Text(copy.startup.retry),
                              )
                            : const CircularProgressIndicator(),
                      )
                    : QrImageView(
                        data: _shareUrl(inviteToken),
                        version: QrVersions.auto,
                        padding: EdgeInsets.zero,
                      ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy.multiplayer.togetherTitle,
                  style: TextStyle(
                    fontSize: t.size.title,
                    fontWeight: t.weight.heavy,
                    color: t.onPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  copy.multiplayer.togetherBody,
                  style: TextStyle(
                    fontSize: t.size.small,
                    height: 1.3,
                    color: t.onPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _CardChip(
                      icon: AppIcons.camera,
                      label: copy.multiplayer.scan,
                      onTap: () => setState(() => _isScanning = true),
                    ),
                    _CardChip(
                      icon: AppIcons.share,
                      label: copy.multiplayer.shareLink,
                      onTap: inviteToken == null
                          ? null
                          : () => _shareInvite(inviteToken),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A button on the accent card: the page's colour on white, rounded.
class _CardChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _CardChip({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.onPrimary,
      borderRadius: t.brXl,
      child: InkWell(
        onTap: onTap,
        borderRadius: t.brXl,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: t.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: t.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rows split by hairlines, with one above the first: a list that reads as
/// part of the page rather than a box on it.
class _Rows extends StatelessWidget {
  final List<Widget> children;

  /// A line over the first row; false straight under a heading, which
  /// ends in one.
  final bool topLine;

  const _Rows({required this.children, this.topLine = true});

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: context.tokens.hairline);
    return DecoratedBox(
      decoration: BoxDecoration(border: topLine ? Border(top: line) : null),
      child: Column(
        children: [
          for (final c in children)
            DecoratedBox(
              decoration: BoxDecoration(border: Border(bottom: line)),
              // Its own surface: a tappable row's ink shows over the
              // sheet's colour rather than under it.
              child: Material(type: MaterialType.transparency, child: c),
            ),
        ],
      ),
    );
  }
}

/// Someone in your session: their emoji on their colour, their name over
/// what they are lifting, and their stage on a block of its colour, as on
/// the workout's status box.
class _SessionRow extends StatelessWidget {
  final VoidCallback onTap;
  final User user;
  final String name;

  /// Their workout's title; empty when they haven't started one.
  final String workout;
  final String? doing;
  final String stage;
  final Color stageColor;

  const _SessionRow({
    required this.onTap,
    required this.user,
    required this.name,
    required this.workout,
    required this.doing,
    required this.stage,
    required this.stageColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            UserSquare(user: user, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                  if (workout.isNotEmpty)
                    Text(
                      workout,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.muted,
                      ),
                    ),
                  if (doing != null)
                    Text.rich(
                      t.figuresIn(
                        doing!,
                        TextStyle(fontSize: t.size.body, color: t.muted),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: stageColor,
                borderRadius: t.brSm,
              ),
              child: Text(
                stage,
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: t.inkOn(stageColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A setting in a friend's panel: its icon, what it is (and, under that,
/// what it means), and its switch. The whole row flips it.
class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? body;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.label,
    this.body,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.hairline)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: value ? t.primary : t.muted),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                  if (body != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      body!,
                      style: TextStyle(
                        fontSize: t.size.small,
                        height: 1.35,
                        color: t.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
