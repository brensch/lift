/// Setup, six steps long: your marker, your unit, which body looks most
/// like you (the muscle charts' body, and where a lift never done starts),
/// your bodyweight for calories, a bot to write your program (optional),
/// and the library templates you want to start with. Finishing calls
/// CompleteOnboarding, which copies the chosen templates — after that the
/// app is usable and nothing else is required, ever.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'dart:math';

import '../../services/app_logger.dart';
import '../../logic/say_error.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart';
import '../../gen/workout/v1/workout.pb.dart' show LibraryTemplate;
import '../../logic/user_profile.dart';
import '../../logic/whimsical_emojis.dart';
import '../../logic/weight_units.dart';
import '../../providers/auth_provider.dart';
import '../../providers/body_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/grpc_client.dart';
import '../../services/health_service.dart';
import '../../services/user_service.dart';
import '../../services/workout_service.dart';
import '../../logic/exercises.dart' show MuscleCatalog;
import '../../services/onboarding_draft.dart';
import '../../services/page_tracker.dart';
import 'steps/bot_step.dart';
import 'steps/figure_step.dart';
import 'steps/marker_step.dart';
import 'steps/templates_step.dart';
import 'steps/unit_step.dart';
import 'steps/weight_step.dart';
import 'widgets/profile_marker_widgets.dart'
    show emojiWindowSize, shuffledEmojiWindow, withSelectedVisible;
import '../../logic/clock.dart';
import '../../widgets/waiting_changes.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late int _step;
  late final AppLifecycleListener _lifecycle;
  late final WorkoutProvider _account;

  // Page-view names for the steps, in the order build() lists them. Numbered
  // so the stats page sorts them as a funnel.
  static const _stepSlugs = [
    '1-marker',
    '2-unit',
    '3-body',
    '4-weight',
    // Between 4 and 5 so the funnel keeps its old step names.
    '4b-bot',
    '5-templates',
  ];
  bool _isSaving = false;

  /// The core has it all: nothing is left to keep.
  bool _finished = false;
  bool _profileLoaded = false;
  bool _profileTouched = false;
  late String _selectedEmoji;
  late String _selectedColorHex;
  late WeightUnit _unit;

  /// The body picked here, from F (0) to M (1); null until one is (the
  /// account's own, when it has one, shows picked).
  double? _mix;

  /// The body to show picked: this setup's, else the account's, else the
  /// middle of the slider, or neither of the two.
  double? _shownBody(SettingsProvider settings) =>
      _mix ??
      (settings.bodyChosen
          ? settings.bodyMix
          : MuscleCatalog.small
          ? 0.5
          : null);

  /// The body picked, kept with the account at once: the first plan
  /// starts its lifts from it.
  void _pickBody(double mix) {
    setState(() => _mix = mix);
    unawaited(context.read<SettingsProvider>().chooseBody(mix));
  }

  /// Kept with the body it is on, so that one is picked too.
  void _pickCake(double cake) {
    final settings = context.read<SettingsProvider>();
    if (_shownBody(settings) case final shown? when _mix == null) {
      _pickBody(shown);
    }
    unawaited(settings.chooseCake(cake));
  }

  final TextEditingController _bodyWeightController = TextEditingController();
  late final BodyProvider _body;

  /// What [_fillBodyWeight] put in the box: while it still says that, the
  /// person hasn't typed over it.
  String _filledBodyWeight = '';
  late List<String> _emojiChoices;
  List<LibraryTemplate>? _library;
  Object? _libraryError;
  final Set<String> _selectedLibraryIds = {};

  /// The ticks are the person's (or the defaults, put there already), so
  /// the library arriving doesn't tick its defaults.
  bool _ticked = false;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    final shuffled = [...whimsicalEmojiCatalog]..shuffle(rng);
    _emojiChoices = shuffled.take(emojiWindowSize).toList();
    // Left part way: on from there, as it was.
    final draft = OnboardingDraft.of(context.read<AuthProvider>().userId);
    // A draft from before the body step was the strength slider there.
    final step = draft?.step == '3-strength' ? '3-body' : draft?.step;
    _step = step == null ? 0 : max(0, _stepSlugs.indexOf(step));
    _selectedEmoji =
        draft?.emoji ?? _emojiChoices[rng.nextInt(emojiWindowSize)];
    _emojiChoices = withSelectedVisible(_emojiChoices, _selectedEmoji);
    _selectedColorHex =
        draft?.colorHex ??
        profileColorHexOptions[rng.nextInt(profileColorHexOptions.length)];
    _profileTouched = draft != null;
    _unit = draft?.unit ?? WeightUnit.WEIGHT_UNIT_LB;
    _mix = draft?.body;
    _bodyWeightController.text = draft?.bodyWeight ?? '';
    _body = context.read<BodyProvider>()..addListener(_fillBodyWeight);
    if (_bodyWeightController.text == _knownBodyWeight()) {
      _filledBodyWeight = _bodyWeightController.text;
    }
    _fillBodyWeight();
    final ticked = draft?.libraryIds;
    if (ticked != null) {
      _ticked = true;
      _selectedLibraryIds.addAll(ticked);
    }
    // On the way to another app, which the phone may close this one for.
    // As soon as it's covered, not once it's hidden: Android's back closes
    // the app so soon after that the write would be lost.
    _lifecycle = AppLifecycleListener(onInactive: _keepDraft);
    _account = context.read<WorkoutProvider>()..addListener(_leaveIfDone);
    unawaited(_loadProfile());
    unawaited(_loadLibrary());
    unawaited(_checkHealth());
  }

  /// The library, fetched up front so the last step is instant. Defaults
  /// come ticked.
  Future<void> _loadLibrary() async {
    try {
      final library = await context
          .read<WorkoutServiceWrapper>()
          .listTemplateLibrary();
      if (!mounted) return;
      setState(() {
        _library = library;
        _libraryError = null;
        if (!_ticked) {
          _ticked = true;
          _selectedLibraryIds.addAll(
            library.where((t) => t.isDefault).map((t) => t.id),
          );
        }
        // A draft may tick one an app update has since taken away.
        _selectedLibraryIds.retainAll(library.map((t) => t.id));
      });
    } catch (e) {
      if (mounted) setState(() => _libraryError = e);
    }
  }

  /// The weight the account has already (Health's, usually), as typed.
  String _knownBodyWeight() =>
      _body.kg > 0 ? bodyWeightText(_body.kg, _unit).split(' ').first : '';

  /// The weight the account has into the box, in the unit picked, unless
  /// something else was typed there.
  void _fillBodyWeight() {
    final text = _bodyWeightController.text;
    if (text != _filledBodyWeight) return;
    _filledBodyWeight = _knownBodyWeight();
    _bodyWeightController.text = _filledBodyWeight;
  }

  /// Whether the button that gets Health's weight shows: not once the app
  /// may read it, when the box fills by itself. An iPhone never says, so
  /// there it is until a weight has come from Health.
  bool _offerHealth = false;

  Future<void> _checkHealth() async {
    if (!HealthService.available) return;
    final allowed = await HealthService.bodyWeightAllowed();
    if (mounted) setState(() => _offerHealth = allowed != true);
  }

  /// The button: Health's weight into the box, over whatever is there.
  Future<void> _weightFromHealth() async {
    final messenger = ScaffoldMessenger.of(context);
    final synced = await _body.syncFromHealth(ask: true);
    if (!mounted) return;
    unawaited(_checkHealth());
    switch (synced) {
      case BodyWeightSynced() || BodyWeightYoursIsNewer():
        _filledBodyWeight = _knownBodyWeight();
        _bodyWeightController.text = _filledBodyWeight;
      case BodyWeightNotInHealth():
        messenger.showSnackBar(SnackBar(content: Text(copy.body.notInHealth)));
      case BodyWeightSyncFailed():
        messenger.showSnackBar(SnackBar(content: Text(copy.body.syncFailed)));
    }
  }

  void _goTo(int step) {
    setState(() => _step = step);
    _keepDraft();
    _leaveIfDone();
  }

  /// Setup turned out to be over: the server brought an account finished on
  /// another phone, or with training in it. Finishing here would write over
  /// its settings. Not while another page is open on top (an import).
  void _leaveIfDone() {
    if (!mounted || _isSaving || _finished) return;
    if (_account.home?.setupDone != true) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _finished = true;
    unawaited(OnboardingDraft.clear(context.read<AuthProvider>().userId ?? ''));
    context.go('/');
  }

  /// Keep what's answered so far: at each page, and as the app leaves the
  /// screen.
  void _keepDraft() {
    final userId = context.read<AuthProvider>().userId;
    if (userId == null || _finished) return;
    unawaited(
      OnboardingDraft.save(
        userId,
        OnboardingDraft(
          step: _stepSlugs[_step],
          emoji: _selectedEmoji,
          colorHex: _selectedColorHex,
          unit: _unit,
          body: _mix,
          bodyWeight: _bodyWeightController.text,
          libraryIds: _ticked ? _selectedLibraryIds.toList() : null,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _account.removeListener(_leaveIfDone);
    _body.removeListener(_fillBodyWeight);
    _bodyWeightController.dispose();
    super.dispose();
  }

  void _refreshEmojiChoices() {
    setState(() => _emojiChoices = shuffledEmojiWindow(_selectedEmoji));
  }

  Future<void> _loadProfile() async {
    if (_profileLoaded) return;
    final auth = context.read<AuthProvider>();
    final userId = auth.userId;
    if (userId == null || userId.isEmpty) {
      _profileLoaded = true;
      return;
    }
    _profileLoaded = true;
    try {
      final user = await UserServiceWrapper(
        context.read<GrpcClient>(),
      ).getUser();
      if (!mounted || user == null || _profileTouched) return;
      const serverDefaultEmoji = '💪';
      final emoji = normalizedProfileEmoji(user.profileEmoji);
      if (emoji == serverDefaultEmoji) return;
      setState(() {
        _selectedEmoji = emoji;
        _selectedColorHex = normalizedProfileColorHex(user.profileColorHex);
        _emojiChoices = withSelectedVisible(_emojiChoices, _selectedEmoji);
      });
    } catch (_) {
      // Keep onboarding defaults if the profile fetch fails.
    }
  }

  /// The weight typed, in kg; 0 when there is none, or when the box still
  /// says what the account already has.
  double _parsedBodyWeightKg() {
    if (_bodyWeightController.text == _filledBodyWeight) return 0;
    final value = parseDisplayWeight(_bodyWeightController.text);
    if (value == null || value <= 0) return 0;
    return isMetricUnit(_unit) ? value : poundsToKilograms(value);
  }

  /// The marker and bodyweight live on the server. Best effort: setup is
  /// local and finishes without it, so a failure is only a note.
  Future<void> _sendProfile() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    void failed() => messenger.showSnackBar(
      SnackBar(content: Text(copy.onboarding.profileFailed)),
    );
    // The marker and bodyweight are kept only on the server: with no
    // session they are not saved, so say so.
    if (!auth.hasServerSession) {
      failed();
      return;
    }
    try {
      final updatedUser = await UserServiceWrapper(context.read<GrpcClient>())
          .updateMyProfile(
            profileEmoji: _selectedEmoji,
            profileColorHex: _selectedColorHex,
            bodyWeightKg: _parsedBodyWeightKg(),
          );
      auth.setProfile(
        profileEmoji: updatedUser.profileEmoji,
        profileColorHex: updatedUser.profileColorHex,
        bodyWeightKg: updatedUser.bodyWeightKg.toDouble(),
      );
    } catch (e) {
      AppLogger.instance.warn('Onboarding', 'profile not kept', error: e);
      failed();
    }
  }

  Future<void> _finish() async {
    if (_isSaving) return;
    // The tap's time: when the body weight entered was weighed.
    final tappedAtMs = Clock.nowMs();
    setState(() => _isSaving = true);
    try {
      // The core records the chosen templates: this is what decides the
      // onboarded gate, and it needs no server.
      final service = context.read<WorkoutServiceWrapper>();
      final auth = context.read<AuthProvider>();
      final settings = context.read<SettingsProvider>();
      // The body picked, if a resumed setup kept it but the account
      // doesn't have it yet (nothing happens when it does).
      final mix = _mix;
      if (mix != null) await settings.chooseBody(mix);
      await service.completeOnboarding(
        unit: _unit,
        libraryIds: _selectedLibraryIds.toList(),
      );
      if (!mounted) return;
      context.read<SettingsProvider>().applyWeightUnitLocally(_unit);
      // The body weight is the account's, with or without the server
      // (_sendProfile puts it on the profile too).
      final bodyWeightKg = _parsedBodyWeightKg();
      if (bodyWeightKg > 0) {
        try {
          await context.read<BodyProvider>().enter(
            bodyWeightKg,
            atMs: tappedAtMs,
            toProfile: false,
          );
        } catch (e) {
          // Out of range: setup still finishes, and it can be entered later.
          AppLogger.instance.warn(
            'Onboarding',
            'body weight not kept',
            error: e,
          );
        }
        if (!mounted) return;
      }

      _finished = true;
      await OnboardingDraft.clear(auth.userId ?? '');
      if (!mounted) return;

      // Profile marker (and bodyweight, for calorie estimates): behind the
      // rest, so a slow server doesn't hold the first workout.
      unawaited(_sendProfile());

      // Refresh home so the router's onboarded gate flips.
      await context.read<WorkoutProvider>().loadActiveWorkout(
        auth.userId ?? '',
      );
      if (!mounted) return;
      context.go('/');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy.onboarding.weight.failed.replaceAll('{error}', sayError(e)),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = <Widget>[
      MarkerStep(
        selectedEmoji: _selectedEmoji,
        selectedColorHex: _selectedColorHex,
        emojiChoices: _emojiChoices,
        onSelectEmoji: (emoji) => setState(() {
          _profileTouched = true;
          _selectedEmoji = emoji;
        }),
        onSelectColor: (hex) => setState(() {
          _profileTouched = true;
          _selectedColorHex = hex;
        }),
        onRefreshEmojis: _refreshEmojiChoices,
        onNext: () => _goTo(1),
      ),
      UnitStep(
        selectedUnit: _unit,
        onSelect: (unit) async {
          setState(() => _unit = unit);
          _fillBodyWeight();
        },
        onBack: () => _goTo(0),
        onNext: () => _goTo(2),
      ),
      FigureStep(
        mix: _shownBody(context.watch<SettingsProvider>()),
        emoji: _selectedEmoji,
        onSlide: (mix) => setState(() => _mix = mix),
        onPick: _pickBody,
        cake: context.watch<SettingsProvider>().cakeSlid,
        onSlideCake: context.read<SettingsProvider>().slideCake,
        onPickCake: _pickCake,
        onBack: () => _goTo(1),
        onNext: () {
          // The account's own, shown picked, counts as this setup's.
          final shown = _shownBody(context.read<SettingsProvider>());
          if (_mix == null && shown != null) _pickBody(shown);
          _goTo(3);
        },
      ),
      WeightStep(
        unit: _unit,
        controller: _bodyWeightController,
        onFromHealth: _offerHealth && !_body.readings.any((r) => r.fromHealth)
            ? _weightFromHealth
            : null,
        healthName: HealthService.available ? HealthService.storeName : '',
        onBack: () => _goTo(2),
        onNext: () {
          if (_library == null && _libraryError == null) {
            unawaited(_loadLibrary());
          }
          _goTo(4);
        },
      ),
      BotStep(
        workouts: context.watch<WorkoutProvider>().templates,
        changes: waitingChangeCards(context),
        onRefresh: context.read<WorkoutProvider>().refreshHome,
        isSaving: _isSaving,
        onBack: () => _goTo(3),
        onSkip: () => _goTo(5),
        onFinish: _finish,
      ),
      TemplatesStep(
        library: _library,
        error: _libraryError,
        selected: _selectedLibraryIds,
        onToggle: (id) => setState(() {
          if (!_selectedLibraryIds.remove(id)) _selectedLibraryIds.add(id);
        }),
        isSaving: _isSaving,
        onBack: () => _goTo(4),
        onFinish: _finish,
      ),
    ];

    // The phone's own back is the page's Back; on the first page it leaves.
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving) _goTo(_step - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: TrackedPage(
                  name: 'onboarding/${_stepSlugs[_step]}',
                  child: steps[_step],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
