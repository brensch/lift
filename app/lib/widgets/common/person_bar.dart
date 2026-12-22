import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../gen/workout/v1/workout.pb.dart' show User;
import '../../logic/user_profile.dart';
import '../../theme/theme_spec.dart';
import 'flat.dart';

/// The top bar of a page about [user], all in their colour, up behind the
/// clock too: the back arrow, their emoji, and their name over [detail].
class PersonBar extends StatelessWidget implements PreferredSizeWidget {
  final User user;
  final String detail;
  final List<Widget>? actions;

  /// The page goes on in their colour from behind the bar
  /// ([Scaffold.extendBodyBehindAppBar]), their emoji big in it: no small
  /// one here, and nothing behind the name until the page scrolls under.
  final bool open;

  const PersonBar({
    super.key,
    required this.user,
    this.detail = '',
    this.actions,
    this.open = false,
    this.behind,
  });

  /// Drawn over the bar's colour and under its words.
  final Widget? behind;

  static const double _height = 64;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final colour = profileColorFromHex(user.profileColorHex);
    final ink = t.inkOn(colour);
    return AppBar(
      backgroundColor: open
          ? WidgetStateColor.resolveWith(
              (states) => states.contains(WidgetState.scrolledUnder)
                  ? colour
                  : colour.withValues(alpha: 0),
            )
          : colour,
      systemOverlayStyle:
          ThemeData.estimateBrightnessForColor(ink) == Brightness.light
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      foregroundColor: ink,
      toolbarHeight: _height,
      titleSpacing: 0,
      shape: open ? const Border() : null,
      actions: actions,
      flexibleSpace: behind,
      title: Row(
        children: [
          if (!open) ...[
            Text(
              normalizedProfileEmoji(user.profileEmoji),
              style: TextStyle(fontSize: t.size.headlineLg, height: 1),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageTitle(user.name, color: ink),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: ink,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
