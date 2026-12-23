/// Every achievement shown as earned, to look at them all: a switch on
/// their page, in debug builds only. What anyone has earned isn't changed.
library;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart';

import '../../gen/workout/v1/group.pb.dart';
import '../../logic/clock.dart';
import 'achievement_pictures.dart';

/// Whether they all are; for as long as the app is open.
final unlockAll = ValueNotifier(false);

/// [achievements] as they are shown: every one earned while [unlockAll] is
/// on, those not earned as of now.
List<Achievement> asShown(List<Achievement> achievements) {
  if (!kDebugMode || !unlockAll.value) return achievements;
  final earned = {
    for (final a in achievements)
      if (a.earnedAtMs > 0) a.key: a,
  };
  final now = Int64(Clock.now().millisecondsSinceEpoch);
  return [
    for (final key in achievementPictures.keys)
      earned[key] ?? Achievement(key: key, earnedAtMs: now),
  ];
}
