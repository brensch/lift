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
import '../logic/user_profile.dart';
import '../providers/settings_provider.dart';
import '../providers/multiplayer_provider.dart';
import '../theme/app_theme.dart';
import 'common/flat.dart';
import 'common/pull_to_close.dart';
import '../theme/theme_spec.dart';
import '../logic/session_state.dart';
import 'participant_ticker.dart';
import 'seconds_builder.dart';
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
    final error = await context.read<MultiplayerProvider>().joinViaInvite(
      scanned,
    );
    if (error == null && mounted) Navigator.pop(context);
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
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error ??
                (on ? copy.multiplayer.notifyOn : copy.multiplayer.notifyOff)
                    .replaceAll('{name}', p.user.name),
          ),
        ),
      );
  }

  Future<void> _askPartner(String partnerUserId, String name) async {
    setState(() => _joiningPartnerId = partnerUserId);
    final mp = context.read<MultiplayerProvider>();
    final error = await mp.requestJoinPartner(partnerUserId);
    if (!mounted) return;
    setState(() => _joiningPartnerId = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? copy.multiplayer.asked.replaceAll('{name}', name),
        ),
      ),
    );
  }

  String _partnerSubtitle(TrainingPartner p) {
    final sessions = p.sessionsTogether;
    final label = sessions == 1
        ? copy.multiplayer.sessionsOne
        : copy.multiplayer.sessions.replaceAll('{n}', '$sessions');
    return '$label · ${_relativeDay(p.lastTrainedAtMs.toInt())}';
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
      ],
    );
  }

  /// The friends section — people you've trained with (minus whoever is already
  /// in your session). Always shown (with a hint when empty) so it's a
  /// first-class part of the screen, not a footnote.
  Widget _friends(List<TrainingPartner> partners, ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FlatHeading(copy.multiplayer.friends),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            partners.isEmpty
                ? copy.multiplayer.friendsBody
                : '${copy.multiplayer.friendsBody} '
                      '${copy.suggestions.canSuggestBody}',
            style: TextStyle(
              fontSize: context.tokens.size.body,
              height: 1.35,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (partners.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: context.tokens.hairline),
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
          _Rows(children: [for (final p in partners) _friendRow(p, cs)]),
      ],
    );
  }

  /// A friend: their emoji, their name (any length: it wraps to a second
  /// line, then ellipses), how often and how lately you've trained, the
  /// bell and Ask. Under the name, in the open: whether they may suggest
  /// workouts to you and, when they let you, sending them one of yours.
  Widget _friendRow(TrainingPartner p, ColorScheme cs) {
    final t = context.tokens;
    final c = copy.suggestions;
    final mine = context.watch<WorkoutProvider>().home?.templates ?? const [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(user: p.user, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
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
                    const SizedBox(height: 2),
                    Text(
                      _partnerSubtitle(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: t.size.small,
                        color: cs.tertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              _bell(p, cs),
              _askButton(p),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            // Under the name, not the emoji.
            padding: const EdgeInsets.only(left: 52, right: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill(
                  icon: p.canSuggestToMe ? AppIcons.check : AppIcons.add,
                  label: c.canSuggest,
                  on: p.canSuggestToMe,
                  onTap: () => context
                      .read<MultiplayerProvider>()
                      .setCanSuggest(p.user.id, !p.canSuggestToMe),
                ),
                if (p.letsMeSuggest && mine.isNotEmpty)
                  _Pill(
                    icon: AppIcons.multiplayer,
                    label: c.suggestWorkout,
                    on: false,
                    onTap: () => _suggestTo(p),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Whether you're told when [p] starts training: on, the ringing bell
  /// in the accent; off, a quiet crossed one.
  Widget _bell(TrainingPartner p, ColorScheme cs) {
    final on = MultiplayerProvider.toldOfStart(p);
    return IconButton(
      tooltip: copy.multiplayer.notifyTooltip,
      isSelected: on,
      visualDensity: VisualDensity.compact,
      onPressed: () => _toggleStartAlert(p),
      icon: Icon(
        on ? AppIcons.notifyOn : AppIcons.notifyOff,
        color: on ? cs.primary : context.tokens.muted,
      ),
    );
  }

  /// Ask [p] to train; while asking, a spinner; asked and waiting, says so.
  Widget _askButton(TrainingPartner p) {
    return _joiningPartnerId == p.user.id
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        // Asked and not yet answered: it says so, and can't
        // be asked again until that request has run out.
        : context.watch<MultiplayerProvider>().isAskPending(p.user.id)
        ? Text(
            copy.multiplayer.pending,
            style: TextStyle(
              fontSize: context.tokens.size.body,
              fontWeight: context.tokens.weight.bold,
              color: context.tokens.muted,
            ),
          )
        : FilledButton.tonal(
            onPressed: () => _askPartner(p.user.id, p.user.name),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(copy.multiplayer.ask),
          );
  }

  /// One of your workouts to suggest to [partner], picked from a sheet.
  Future<void> _suggestTo(TrainingPartner partner) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.sheetColor(context),
      builder: (sheet) {
        final t = sheet.tokens;
        final c = copy.suggestions;
        final mp = sheet.read<MultiplayerProvider>();
        final mine = sheet.watch<WorkoutProvider>().home?.templates ?? const [];
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: AppTheme.sheetHandle(sheet)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Text(
                    partner.user.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.titleLg,
                      fontWeight: t.weight.heavy,
                    ),
                  ),
                ),
                FlatHeading(c.suggestWorkout),
                for (final template in mine)
                  FlatRow(
                    label: template.name,
                    onTap: () async {
                      final error = await mp.suggestWorkout(
                        partner.user.id,
                        template.id,
                      );
                      showToast(
                        msg:
                            error ??
                            c.sent.replaceAll('{name}', partner.user.name),
                      );
                      if (error == null && sheet.mounted) {
                        Navigator.of(sheet).pop();
                      }
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final mp = context.watch<MultiplayerProvider>();
    final cs = Theme.of(context).colorScheme;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final inviteToken = mp.myInviteToken;
    // Don't offer to invite someone who's already in the session.
    final sessionMemberIds = mp.participants.map((p) => p.user.id).toSet();
    final invitablePartners = mp.trainingPartners
        .where((p) => !sessionMemberIds.contains(p.user.id))
        .toList();

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.9),
        // No side borders: the Scan band and lists run to the very edge.
        color: AppTheme.sheetColor(context),
        padding: const EdgeInsets.only(bottom: 16),
        // The handle and title stay put above what scrolls: a drag there
        // is the sheet's own, down to close it. Taller than the screen
        // (a short phone, large text, the camera, many friends), the rest
        // scrolls, and pulled down from its top it closes the sheet too.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: AppTheme.sheetHandle(context)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: PageTitle(copy.multiplayer.title),
            ),
            Flexible(
              child: PullToClose(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    if (_isScanning)
                      Column(
                        children: [
                          SizedBox(
                            height: 320,
                            child: MobileScanner(onDetect: _handleScan),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            copy.multiplayer.scanPrompt,
                            style: TextStyle(
                              fontSize: context.tokens.size.body,
                              fontWeight: context.tokens.weight.bold,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: () =>
                                setState(() => _isScanning = false),
                            child: Text(copy.multiplayer.scanCancel),
                          ),
                        ],
                      )
                    else if (inviteToken == null)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else ...[
                      // Joining and inviting in one row, so the friends
                      // below get the room: your code small (tapped, it
                      // shows big for a friend to scan), Scan theirs, or
                      // share your link.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Row(
                          children: [
                            Tooltip(
                              message: copy.multiplayer.yourCode,
                              child: InkWell(
                                onTap: () => _showCode(inviteToken),
                                borderRadius: context.tokens.brMd,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: context.tokens.lightBackdrop,
                                    borderRadius: context.tokens.brMd,
                                    border: Border.all(color: cs.outline),
                                  ),
                                  child: QrImageView(
                                    data: _shareUrl(inviteToken),
                                    version: QrVersions.auto,
                                    size: 48,
                                    padding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 56,
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      setState(() => _isScanning = true),
                                  icon: const Icon(AppIcons.camera, size: 22),
                                  label: Text(
                                    copy.multiplayer.scan,
                                    style: TextStyle(
                                      fontSize: context.tokens.size.bodyLg,
                                      fontWeight: context.tokens.weight.heavy,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 56,
                              child: OutlinedButton.icon(
                                onPressed: () => _shareInvite(inviteToken),
                                icon: const Icon(AppIcons.export, size: 18),
                                label: Text(copy.multiplayer.shareLink),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _currentSession(mp, cs),
                      _friends(invitablePartners, cs),
                    ],
                  ],
                ),
              ),
            ),
          ],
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
  final User user;
  final String name;

  /// Their workout's title; empty when they haven't started one.
  final String workout;
  final String? doing;
  final String stage;
  final Color stageColor;

  const _SessionRow({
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          _Avatar(user: user, size: 40),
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
            decoration: BoxDecoration(color: stageColor, borderRadius: t.brSm),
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
    );
  }
}

/// A small rounded toggle or action under a friend's name: on, filled in
/// the accent; off, an outline.
class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  const _Pill({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = on ? t.onPrimary : t.text;
    return Material(
      color: on ? t.primary : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: t.brXl,
        side: BorderSide(color: on ? t.primary : t.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: t.size.small,
                    fontWeight: t.weight.bold,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Someone's emoji on a square of their colour, as on the workout banner.
class _Avatar extends StatelessWidget {
  final User user;
  final double size;

  const _Avatar({required this.user, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: profileColorFromHex(user.profileColorHex),
        borderRadius: context.tokens.brSm,
      ),
      child: Text(
        normalizedProfileEmoji(user.profileEmoji),
        style: TextStyle(fontSize: context.tokens.size.bodyLg, height: 1),
      ),
    );
  }
}
