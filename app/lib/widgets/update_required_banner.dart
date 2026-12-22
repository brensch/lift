/// A banner over the top of the app once the server has turned this
/// version away (`MIN_APP_VERSION`, [AccountSync.updateRequired]): sync is
/// off until the app is updated, and everything else works as it does with
/// no connection.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../gen/copy.dart';
import '../providers/workout_provider.dart';
import '../services/account_sync.dart';
import '../theme/theme_spec.dart';

class UpdateRequiredBanner extends StatelessWidget {
  final Widget child;

  const UpdateRequiredBanner({super.key, required this.child});

  static final _appStore = Uri.parse(
    'https://apps.apple.com/us/app/schlift/id6761754276',
  );
  static final _playStore = Uri.parse(
    'https://play.google.com/store/apps/details?id=com.brensch.schlift',
  );

  /// This app's page in its platform's store.
  static Future<void> openStore() => launchUrl(
    defaultTargetPlatform == TargetPlatform.iOS ? _appStore : _playStore,
    mode: LaunchMode.externalApplication,
  );

  /// Whether the update stops Home: turned away before the account was on
  /// this phone, so nothing loads and Home says so whole, in place of this
  /// banner.
  static bool stopsHome(BuildContext context) {
    final required = context.select<AccountSync?, bool>(
      (sync) => sync?.updateRequired ?? false,
    );
    final nothing = context.select<WorkoutProvider?, bool>(
      (wp) => wp != null && wp.home == null && !wp.hasActiveWorkout,
    );
    return required && nothing;
  }

  @override
  Widget build(BuildContext context) {
    // Not when Home says it whole: one ask to update, not two.
    final required =
        context.select<AccountSync, bool>((sync) => sync.updateRequired) &&
        !stopsHome(context);
    final t = context.tokens;
    // The same tree either way, so the app under it keeps its state.
    return Column(
      children: [
        // Like the join-request banner: a panel with a rule under it.
        if (required)
          Material(
            color: t.panel,
            shape: Border(bottom: BorderSide(color: t.primary, width: 2)),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            copy.updateRequired.title,
                            style: TextStyle(
                              color: t.text,
                              fontWeight: t.weight.bold,
                              fontSize: t.size.body,
                            ),
                          ),
                          Text(
                            copy.updateRequired.body,
                            style: TextStyle(color: t.text),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: openStore,
                      child: Text(copy.updateRequired.button),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            // The banner took the status bar's inset.
            removeTop: required,
            child: child,
          ),
        ),
      ],
    );
  }
}

/// The ask to update, whole: where nothing can be done until the app is
/// updated (Home with no account yet, multiplayer). [more] is a last line
/// of the page's own.
class UpdateAsk extends StatelessWidget {
  final String? more;

  const UpdateAsk({super.key, this.more});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.updateRequired;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              c.title,
              style: TextStyle(
                fontSize: t.size.title,
                fontWeight: t.weight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(c.pageBody, textAlign: TextAlign.center),
            if (more case final more?) ...[
              const SizedBox(height: 12),
              Text(
                more,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: t.weight.bold),
              ),
            ],
            const SizedBox(height: 16),
            Text(c.present, style: TextStyle(fontSize: t.size.displayLg)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: UpdateRequiredBanner.openStore,
              child: Text(c.button),
            ),
          ],
        ),
      ),
    );
  }
}
