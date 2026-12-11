import 'package:material_ui/material_ui.dart';

import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/user_profile.dart';
import '../theme/theme_spec.dart';

/// A person as the app shows them small: their emoji on their colour, in
/// a rounded square [size] across.
class UserSquare extends StatelessWidget {
  final User user;
  final double size;

  /// Their emoji's size; the theme's large body text when null.
  final double? emojiSize;

  const UserSquare({
    super.key,
    required this.user,
    this.size = 32,
    this.emojiSize,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: profileColorFromHex(user.profileColorHex),
        borderRadius: t.brSm,
      ),
      child: Text(
        normalizedProfileEmoji(user.profileEmoji),
        style: TextStyle(fontSize: emojiSize ?? t.size.bodyLg, height: 1),
      ),
    );
  }
}
