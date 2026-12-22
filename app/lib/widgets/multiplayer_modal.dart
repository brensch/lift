import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../screens/gym_bro_screen.dart';
import '../screens/leaderboard_screen.dart';
import '../services/account_sync.dart';
import '../services/toast.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../logic/exercises.dart';
import '../logic/set_labels.dart';
import '../providers/settings_provider.dart';
import '../providers/multiplayer_provider.dart';
import 'common/flat.dart';
import 'dialogs/confirm_dialog.dart';
import '../theme/theme_spec.dart';
import '../logic/session_state.dart';
import 'participant_ticker.dart';
import 'seconds_builder.dart';
import 'user_square.dart';
import '../theme/app_icons.dart';
import 'multiplayer_rows.dart';
import 'update_required_banner.dart';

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

  @override
  void initState() {
    super.initState();
    // Populate the friends list for quick re-pairing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || context.read<AccountSync?>()?.updateRequired == true) {
        return;
      }
      context.read<MultiplayerProvider>().loadTrainingPartners();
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

  /// Someone training with you now: their emoji on their colour, name,
  /// the workout and set they are on, and its stage, turning over when
  /// their rest runs out. Tapped, their page.
  Widget _sessionRow(ParticipantStatus p) {
    return SecondsBuilder(
      origins: stageOrigins(p.hasStateSnapshot() ? p.stateSnapshot : null),
      builder: (_, nowMs) {
        final status = describeParticipantStatus(
          p,
          tokens: context.tokens,
          nowMs: nowMs,
        );
        final set = status.proposedSet;
        final unit = context.watch<SettingsProvider>().weightUnit;
        return SessionRow(
          // Their page, as from the gym bros below.
          onTap: () => openGymBro(context, p.user.id),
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

  /// Your gym bros in one list: whoever trains with you now first, with
  /// what they are doing, then the rest. In a session, the way out under
  /// it. Empty, a hint.
  Widget _people(MultiplayerProvider mp, ColorScheme cs) {
    final here = mp.participants;
    final hereIds = here.map((p) => p.user.id).toSet();
    final rest = [
      for (final p in mp.trainingPartners)
        if (!hereIds.contains(p.user.id)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: FlatHeading(copy.multiplayer.friends)),
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: TextButton.icon(
                onPressed: () => openLeaderboard(context),
                iconAlignment: IconAlignment.end,
                icon: const Icon(AppIcons.forward, size: 18),
                label: Text(copy.multiplayer.leaderboard),
              ),
            ),
          ],
        ),
        if (here.isEmpty && rest.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              border: RowLines(context.tokens.hairline),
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
          MultiplayerRows(
            children: [
              for (final p in here) _sessionRow(p),
              for (final p in rest) _friendRow(p),
            ],
          ),
        if (here.isNotEmpty)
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

  /// A friend: their emoji on their colour, their name (any length: it
  /// wraps to a second line, then ellipses), the button that asks them to
  /// train, and the arrow to their page, where everything else is.
  Widget _friendRow(TrainingPartner p) {
    final t = context.tokens;
    return InkWell(
      onTap: () => openGymBro(context, p.user.id),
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
    // Turned away as too old: the server answers nothing until it's
    // updated, so this page says so instead.
    final updateRequired = context.select<AccountSync?, bool>(
      (sync) => sync?.updateRequired ?? false,
    );
    if (updateRequired) {
      return Scaffold(
        appBar: AppBar(title: PageTitle(copy.multiplayer.title)),
        body: Center(
          child: SingleChildScrollView(
            child: UpdateAsk(more: copy.multiplayer.updateFirst),
          ),
        ),
      );
    }

    final mp = context.watch<MultiplayerProvider>();
    final cs = Theme.of(context).colorScheme;
    final inviteToken = mp.myInviteToken;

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
            _people(mp, cs),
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
                    CardChip(
                      icon: AppIcons.camera,
                      label: copy.multiplayer.scan,
                      onTap: () => setState(() => _isScanning = true),
                    ),
                    CardChip(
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
