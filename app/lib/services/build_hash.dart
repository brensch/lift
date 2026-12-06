/// The commit this build was made from, as its short hash.
///
/// The platform builds put it in by themselves (scripts/with_git_hash.sh for
/// iOS and Linux, app/android/app/build.gradle.kts for Android), so every
/// build has it: store releases, `flutter run`, Xcode, Android Studio. A
/// `--dart-define=GIT_HASH=...` overrides it. "unknown" means the build found
/// no git and was given none, which is worth noticing, not a normal state.
const String buildHash = _define == '' ? 'unknown' : _define;

const String _define = String.fromEnvironment('GIT_HASH');
