/// A timer or stopwatch of yours as a row of the bar under every screen,
/// with its buttons, its length typed as a microwave takes it.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/session_state.dart';
import '../../logic/workout_timers.dart';
import '../../services/app_navigation.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../providers/workout_provider.dart';
import '../../tutorial/tutorial_target.dart';
import '../../logic/clock.dart';
import 'fullscreen_timer.dart';

/// Start or pause, and reset.
class _Controls extends StatelessWidget {
  final bool running;
  final VoidCallback onToggle;
  final VoidCallback onReset;

  const _Controls({
    required this.running,
    required this.onToggle,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final c = copy.clockPage;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: onToggle,
              icon: Icon(running ? AppIcons.pause : AppIcons.play),
              label: Text(running ? c.pause : c.start),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: onReset,
            icon: const Icon(AppIcons.reset),
            label: Text(c.reset),
          ),
        ),
      ],
    );
  }
}

/// What [w] shows at a moment: what it is, its time, and its colour.
TimerReading _reading(BuildContext context, WorkoutTimer w, DateTime now) {
  final t = context.tokens;
  final c = copy.clockPage;
  if (w.isStopwatch) {
    return (
      label: c.stopwatch,
      text: clockText(w.at(now).inSeconds),
      color: w.running ? t.text : t.muted,
    );
  }
  // Rounded up: it shows 0:00 only once it has run out.
  final seconds = (w.at(now).inMilliseconds + 999) ~/ 1000;
  return (
    label: c.timer,
    text: clockText(seconds),
    color: w.running
        ? t.resting
        : seconds == 0
        ? t.short
        : t.muted,
  );
}

/// A timer or stopwatch in the bar under every screen: one row, its time
/// in the big clocks' figures, and its buttons (start or stop, fullscreen,
/// remove) at the right. A timer's pencil types its length in place of its
/// time, microwave style, the row staying the size it is.
class TimerRow extends StatefulWidget {
  final WorkoutTimer timer;

  const TimerRow({super.key, required this.timer});

  @override
  State<TimerRow> createState() => _TimerRowState();
}

class _TimerRowState extends State<TimerRow> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _blink;
  bool _cursorOn = true;

  late final WorkoutTimers _timers = context.read<WorkoutProvider>().timers;
  bool get _editing => _focus.hasFocus;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() => _cursorOn = true));
    _focus.addListener(() {
      _blink?.cancel();
      if (_focus.hasFocus) {
        _text.clear();
        _cursorOn = true;
        _blink = Timer.periodic(
          const Duration(milliseconds: 530),
          (_) => setState(() => _cursorOn = !_cursorOn),
        );
        _timers.editing.value = widget.timer.id;
      } else {
        _commit();
        if (_timers.editing.value == widget.timer.id) {
          _timers.editing.value = null;
        }
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _blink?.cancel();
    if (_timers.editing.value == widget.timer.id) {
      _timers.editing.value = null;
    }
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// What was typed becomes the timer's length; nothing typed changes
  /// nothing.
  void _commit() {
    final typed = _text.text;
    _text.clear();
    if (typed.isEmpty) return;
    final length = microwaveLength(typed);
    if (length > Duration.zero) _timers.setLength(widget.timer, length);
  }

  void _edit() {
    if (_editing) {
      _focus.unfocus();
    } else {
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.clockPage;
    final w = widget.timer;
    return ListenableBuilder(
      listenable: _timers,
      builder: (context, _) {
        final r = _reading(context, w, Clock.now());
        final figures = t.mono(
          TextStyle(
            fontSize: t.size.headline,
            fontWeight: t.weight.bold,
            color: _editing ? t.text : r.color,
            height: 1,
          ),
        );
        Widget button(String tip, IconData icon, VoidCallback onTap) =>
            IconButton(
              tooltip: tip,
              visualDensity: VisualDensity.compact,
              onPressed: onTap,
              icon: Icon(icon, size: 22, color: t.text),
            );
        // Its own taps: none of them is the banner's (back to the workout).
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: w.isStopwatch ? () {} : _focus.requestFocus,
          child: TutorialTarget(
            id: 'timer_row',
            radius: t.brMd,
            child: Container(
              decoration: BoxDecoration(
                color: t.panel,
                borderRadius: t.brMd,
                border: Border.all(color: t.outline.withValues(alpha: 0.5)),
              ),
              padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
              child: Row(
                children: [
                  Icon(
                    w.isStopwatch ? AppIcons.timer : AppIcons.hourglass,
                    size: t.size.bodyLg,
                    color: r.color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        // The box typed into is out of sight; what you see
                        // is the typing in the timer's own figures.
                        if (!w.isStopwatch)
                          Positioned(
                            left: 0,
                            top: 0,
                            width: 1,
                            height: 1,
                            child: Opacity(
                              opacity: 0,
                              child: TextField(
                                controller: _text,
                                focusNode: _focus,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                inputFormatters: [_MicrowaveFormatter()],
                                enableInteractiveSelection: false,
                                onSubmitted: (_) => _focus.unfocus(),
                                decoration: const InputDecoration.collapsed(
                                  hintText: null,
                                ),
                              ),
                            ),
                          ),
                        // Smaller rather than into the buttons.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _editing
                                    ? (_text.text.isEmpty ? '0:00' : _text.text)
                                    : r.text,
                                maxLines: 1,
                                style: figures,
                              ),
                              if (_editing)
                                Container(
                                  width: 3,
                                  height: t.size.headline,
                                  margin: const EdgeInsets.only(left: 2),
                                  color: t.primary.withValues(
                                    alpha: _cursorOn ? 1 : 0,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!w.isStopwatch)
                    button(
                      _editing ? c.done : c.edit,
                      _editing ? AppIcons.check : AppIcons.edit,
                      _edit,
                    ),
                  button(
                    w.running ? c.pause : c.start,
                    w.running ? AppIcons.pause : AppIcons.play,
                    () {
                      _focus.unfocus();
                      _timers.toggle(w);
                    },
                  ),
                  button(c.reset, AppIcons.reset, () {
                    _focus.unfocus();
                    _timers.reset(w);
                  }),
                  button(
                    c.fullscreen,
                    AppIcons.fullscreen,
                    () => fromBar(
                      context,
                      (page) => openFullscreenTimer(
                        page,
                        (context, now) => _reading(context, w, now),
                        controls: (context) => _Controls(
                          running: w.running,
                          onToggle: () => _timers.toggle(w),
                          onReset: () => _timers.reset(w),
                        ),
                      ),
                    ),
                  ),
                  TutorialTarget(
                    id: 'timer_delete',
                    child: button(
                      c.remove,
                      AppIcons.delete,
                      () => _timers.remove(w),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Digits typed as a microwave takes them, the last two the seconds:
/// "5" is 0:05, "130" is 1:30, "1000" is 10:00. At most four.
String microwaveText(String digits) {
  final d = digits.replaceAll(RegExp(r'[^0-9]'), '');
  final kept = d.length > 4 ? d.substring(d.length - 4) : d;
  final padded = kept.padLeft(3, '0');
  final minutes = int.parse(padded.substring(0, padded.length - 2));
  return '$minutes:${padded.substring(padded.length - 2)}';
}

/// The length [microwaveText] shows ("1:30" is 90 seconds; "0:99" 99).
Duration microwaveLength(String text) {
  final parts = text.split(':');
  final minutes = int.tryParse(parts.first) ?? 0;
  final seconds = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return Duration(seconds: minutes * 60 + seconds);
}

class _MicrowaveFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final trimmed = digits.replaceFirst(RegExp(r'^0+'), '');
    final text = trimmed.isEmpty ? '' : microwaveText(trimmed);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
