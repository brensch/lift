/// Setup as far as someone has got with it, so closing the app part way
/// (the bot step sends them to another app, and the phone may well close
/// this one meanwhile) carries on from the same page with the same answers.
///
/// Device storage, not the account: nothing is decided until setup is
/// finished, when the core records it (`CompleteOnboarding`) and the draft
/// goes. Keyed per account, like [FirstWorkout].
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../gen/workout/v1/settings.pbenum.dart';
import '../gen/workout/v1/workout.pb.dart' show GetHomeResponse;
import 'app_logger.dart';

class OnboardingDraft {
  /// The page they were on, by its page-view name.
  final String step;
  final String emoji;
  final String colorHex;
  final WeightUnit unit;

  /// The body picked, from M (0) to F (1); null until one is.
  final double? body;

  /// What they typed, in [unit].
  final String bodyWeight;

  /// The library entries ticked; null until the library was read.
  final List<String>? libraryIds;

  const OnboardingDraft({
    required this.step,
    required this.emoji,
    required this.colorHex,
    required this.unit,
    required this.body,
    required this.bodyWeight,
    required this.libraryIds,
  });

  factory OnboardingDraft._fromJson(
    Map<String, dynamic> json,
  ) => OnboardingDraft(
    step: json['step'] as String,
    emoji: json['emoji'] as String,
    colorHex: json['color_hex'] as String,
    unit: WeightUnit.valueOf(json['unit'] as int) ?? WeightUnit.WEIGHT_UNIT_LB,
    body: switch (json['body'] ?? json['figure']) {
      // Kept by an app from before the slider.
      final String figure => figure == 'f' ? 1 : 0,
      final Object? mix => (mix as num?)?.toDouble(),
    },
    bodyWeight: json['body_weight'] as String,
    libraryIds: (json['library_ids'] as List?)?.cast<String>(),
  );

  Map<String, dynamic> _toJson() => {
    'step': step,
    'emoji': emoji,
    'color_hex': colorHex,
    'unit': unit.value,
    'body': body,
    'body_weight': bodyWeight,
    'library_ids': libraryIds,
  };

  static String _key(String userId) => 'onboarding_draft_v1.$userId';

  /// The drafts read or kept since the app started, by account.
  static final Map<String, OnboardingDraft> _drafts = {};

  /// Read [userId]'s draft, before Home is: the router and the setup page
  /// then have it at once ([of]).
  static Future<void> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    OnboardingDraft? draft;
    try {
      final saved = prefs.getString(_key(userId));
      if (saved != null) {
        draft = OnboardingDraft._fromJson(
          jsonDecode(saved) as Map<String, dynamic>,
        );
      }
    } catch (e) {
      // Setup starts from the top, as it did before there were drafts.
      AppLogger.instance.warn('Onboarding', 'draft unreadable', error: e);
    }
    if (draft == null) {
      _drafts.remove(userId);
    } else {
      _drafts[userId] = draft;
    }
  }

  /// [userId]'s draft, or null: none, or not [load]ed.
  static OnboardingDraft? of(String? userId) => _drafts[userId];

  static Future<void> save(String userId, OnboardingDraft draft) async {
    _drafts[userId] = draft;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), jsonEncode(draft._toJson()));
  }

  /// Setup is finished.
  static Future<void> clear(String userId) async {
    _drafts.remove(userId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(userId));
  }

  /// Whether [userId], whose home is [home], belongs in setup: the account
  /// has nothing yet, or setup was left part way. A bot that saved its
  /// workouts while the app was closed makes the account count as set up,
  /// but the unit, the body and the rest are still in the draft.
  /// Once setup was finished anywhere, or anything trained or imported, a
  /// draft counts for nothing: finishing it would write over their settings.
  static bool needsSetup(String? userId, GetHomeResponse? home) {
    if (home == null) return false;
    if (!home.onboarded) return true;
    return of(userId) != null && !home.setupDone;
  }

  /// Drop [userId]'s draft if [home], theirs, says setup is over.
  static Future<void> settle(String userId, GetHomeResponse? home) async {
    if (home != null && home.setupDone && of(userId) != null) {
      await clear(userId);
    }
  }
}
