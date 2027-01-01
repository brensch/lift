import 'package:flutter/widgets.dart';

/// Every icon the app draws, by what it means: Phosphor (phosphoricons.com,
/// MIT), regular weight. The phosphor_flutter package is a dependency only
/// for its bundled icon fonts; its Dart classes don't compile on current
/// Flutter, so the icons are plain IconData into those fonts. To change the
/// weight, change [_family] (PhosphorLight, PhosphorBold, PhosphorThin, …;
/// the code points are the same in every weight). Widgets use
/// `AppIcons.x`, never `Icons.x`.
abstract final class AppIcons {
  static const _family = 'PhosphorRegular';
  static const _package = 'phosphor_flutter';

  /// The filled weight, for the few icons that say "on" by being solid.
  static const _fill = 'PhosphorFill';

  /// Phosphor `plus`.
  static const add = IconData(
    0xe3d4,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `paperPlaneTilt`: send someone a request.
  static const send = IconData(
    0xe398,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `skipForward`: skip the warmup up next.
  static const skip = IconData(
    0xe5a6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `quotes`: the motivational quotes.
  static const quotes = IconData(
    0xe660,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `swap`: one lift in another's place, or a number counting
  /// something else.
  static const swap = IconData(
    0xe83c,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `link`: lifts joined in a superset.
  static const link = IconData(
    0xe2e2,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowCounterClockwise`: take back a set done.
  static const undo = IconData(
    0xe038,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `plusCircle`.
  static const addCircle = IconData(
    0xe3d6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `robot`: an assistant (a bot connected over MCP).
  static const bot = IconData(
    0xe762,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `article`.
  static const article = IconData(
    0xe0a8,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `cloud`.
  static const cloud = IconData(
    0xe1aa,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `downloadSimple`.
  static const download = IconData(
    0xe20c,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `uploadSimple`.
  static const upload = IconData(
    0xe4c0,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowLeft`.
  static const back = IconData(
    0xe058,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `clipboardText`: the program.
  static const program = IconData(
    0xe198,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `ruler`: the Measure page.
  static const measure = IconData(
    0xe6b8,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `personSimple`.
  static const bodyWeight = IconData(
    0xe72e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `personArmsSpread`: the muscles page.
  static const muscles = IconData(
    0xecfe,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `gender-intersex`: both signs on one circle.
  static const bothGenders = IconData(
    0xe6e6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `cake`.
  static const cake = IconData(
    0xe780,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `camera`.
  static const camera = IconData(
    0xe10e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `check`.
  static const check = IconData(
    0xe182,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `checkCircle`.
  static const checkCircle = IconData(
    0xe184,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `square`: a tick box.
  static const box = IconData(
    0xe45e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `checkSquare`: a tick box, ticked.
  static const boxTicked = IconData(
    0xe186,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `circle`.
  static const circle = IconData(
    0xe18a,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `x`.
  static const close = IconData(
    0xe4f6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `copy`.
  static const copy = IconData(
    0xe1ca,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `bug`.
  static const debug = IconData(
    0xe5f4,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `trash`.
  static const delete = IconData(
    0xe4a6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `dotsSixVertical`.
  static const drag = IconData(
    0xeae2,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `pencilSimple`.
  static const edit = IconData(
    0xe3b4,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `caretDown`.
  static const expandDown = IconData(
    0xe136,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `caretUp`.
  static const expandUp = IconData(
    0xe13c,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `export`.
  static const export = IconData(
    0xeaf0,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `fingerprint`.
  static const fingerprint = IconData(
    0xe23e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `caretLeft`: [forward]'s other way.
  static const backward = IconData(
    0xe138,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowSquareOut`: a part of a page that opens its own.
  static const opensPage = IconData(
    0xe5de,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `caretRight`.
  static const forward = IconData(
    0xe13a,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `trophy`: a record set.
  static const trophy = IconData(
    0xe67e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `heart`.
  static const heart = IconData(
    0xe2a8,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `clock`.
  static const clock = IconData(
    0xe19a,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `clockCounterClockwise`.
  static const history = IconData(
    0xe1a0,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `info`.
  static const info = IconData(
    0xe2ce,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `key`.
  static const key = IconData(
    0xe2d6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `lightning`.
  static const lightning = IconData(
    0xe2de,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `funnelSimple`: narrow a list down.
  static const filter = IconData(
    0xe268,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `slidersHorizontal`.
  static const manage = IconData(
    0xe434,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `signOut`.
  static const logout = IconData(
    0xe42a,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `mathOperations`.
  static const maths = IconData(
    0xe31e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `list`.
  static const menu = IconData(
    0xe2f0,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `usersThree`.
  static const multiplayer = IconData(
    0xe68e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `bell`.
  static const notifications = IconData(
    0xe0ce,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `bellRinging`: told when a friend starts training.
  static const notifyOn = IconData(
    0xe5e8,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `bellSlash`: not told.
  static const notifyOff = IconData(
    0xe0d4,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `bell`, filled: a gym bro's start is told.
  static const bellOn = IconData(
    0xe0ce,
    fontFamily: _fill,
    fontPackage: _package,
  );

  /// Phosphor `bell`: a gym bro's start isn't told.
  static const bellOff = IconData(
    0xe0ce,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `fire`, filled: a week of a streak.
  static const streak = IconData(
    0xe242,
    fontFamily: _fill,
    fontPackage: _package,
  );

  /// Phosphor `ranking`: the leaderboard.
  static const leaderboard = IconData(
    0xed62,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowUpRight`: a line that opens a page of its own.
  static const goTo = IconData(
    0xe092,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowSquareOut`.
  static const openExternal = IconData(
    0xe5de,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `barbell`: the app's icon, in Settings.
  static const appIcon = IconData(
    0xe0b6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `palette`.
  static const palette = IconData(
    0xe6c8,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `chartBar`.
  static const progress = IconData(
    0xe150,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowsClockwise`.
  static const refresh = IconData(
    0xe094,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `minus`.
  static const remove = IconData(
    0xe32a,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `minusCircle`.
  static const removeCircle = IconData(
    0xe32c,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `magnifyingGlass`.
  static const search = IconData(
    0xe30c,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `gear`.
  static const settings = IconData(
    0xe270,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `shareNetwork`.
  static const share = IconData(
    0xe408,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `star`.
  static const star = IconData(
    0xe46a,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `graduationCap`.
  static const tutorial = IconData(
    0xe62c,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `watch`.
  static const watch = IconData(
    0xe4e6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `scales`.
  static const weightUnit = IconData(
    0xe750,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `barbell`.
  static const workout = IconData(
    0xe0b6,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `notepad`: a note written during a workout.
  static const note = IconData(
    0xe63e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `timer`: the workout clock and its timers.
  static const timer = IconData(
    0xe492,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `hourglassMedium`: a timer that counts down.
  static const hourglass = IconData(
    0xe2b8,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `play`.
  static const play = IconData(
    0xe3d0,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `pause`.
  static const pause = IconData(
    0xe39e,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `arrowCounterClockwise`: back to the start.
  static const reset = IconData(
    0xe038,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `listBullets`: the log of sets done.
  static const log = IconData(
    0xe2f2,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `cornersOut`: show it fullscreen.
  static const fullscreen = IconData(
    0xe1d0,
    fontFamily: _family,
    fontPackage: _package,
  );

  /// Phosphor `cornersIn`: leave fullscreen.
  static const exitFullscreen = IconData(
    0xe1ce,
    fontFamily: _family,
    fontPackage: _package,
  );
}
