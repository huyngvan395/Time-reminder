import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/entities/reminder.dart';
import '../../services/alarm_audio_service.dart';

/// The ringing alarm. Always dark, so it is easy on the eyes at night.
class FullScreenAlarmScreen extends StatefulWidget {
  final Reminder reminder;
  final AppStrings strings;
  final String globalDefaultSoundId;
  final VoidCallback onDismissed;
  final ValueChanged<int> onSnoozed;
  final VoidCallback onMissed;

  const FullScreenAlarmScreen({
    super.key,
    required this.reminder,
    required this.strings,
    this.globalDefaultSoundId = AppConstants.defaultRingtoneId,
    required this.onDismissed,
    required this.onSnoozed,
    required this.onMissed,
  });

  @override
  State<FullScreenAlarmScreen> createState() => _FullScreenAlarmScreenState();
}

class _FullScreenAlarmScreenState extends State<FullScreenAlarmScreen> {
  late final Timer _clock;
  late final Timer _autoSilence;
  DateTime _now = DateTime.now();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
    // Android times out its own alarms and closes this page; the extra seconds
    // leave that to it, so this only acts when Flutter is doing the ringing.
    _autoSilence = Timer(
      AppConstants.autoSilenceAfter + const Duration(seconds: 15),
      () => _close(widget.onMissed),
    );
    AlarmAudioService.instance.startAlarm(
      soundId: widget.reminder.alarmSoundId,
      globalDefaultId: widget.globalDefaultSoundId,
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    _autoSilence.cancel();
    if (!_closing) AlarmAudioService.instance.stopAlarm();
    super.dispose();
  }

  void _close(VoidCallback report) {
    if (_closing) return;
    _closing = true;
    HapticFeedback.heavyImpact();
    // Not awaited: a stuck audio player must not swallow the user's answer.
    unawaited(AlarmAudioService.instance.stopAlarm());
    report();
    Navigator.of(context).pop();
  }

  void _dismiss() => _close(widget.onDismissed);

  void _snooze() =>
      _close(() => widget.onSnoozed(widget.reminder.snoozeIntervalMinutes));

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Theme(
          data: AppTheme.dark,
          child: Builder(builder: _page),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final s = widget.strings;
    final r = widget.reminder;
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 48, bottom: 24),
                    child: Column(
                      children: [
                        _ClockDial(now: _now, strings: s),
                        const SizedBox(height: 36),
                        Text(
                          r.title,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineMedium,
                        ),
                        if (r.notes.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            r.notes,
                            textAlign: TextAlign.center,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyLarge!
                                .copyWith(color: p.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      children: [
                        if (r.canSnooze)
                          SizedBox(
                            width: double.infinity,
                            height: 64,
                            child: FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                backgroundColor: p.surfaceHigh,
                                foregroundColor: p.textPrimary,
                                shape: const StadiumBorder(),
                              ),
                              onPressed: _snooze,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.snooze_rounded),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      s.snoozeFor(r.snoozeIntervalMinutes),
                                      style: text.titleMedium,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    s.snoozesLeft(
                                      r.maxSnoozeCount - r.currentSnoozeCount,
                                    ),
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Text(s.snoozeLimitReached, style: text.bodyMedium),
                        const SizedBox(height: 14),
                        switch (r.dismissChallenge) {
                          DismissChallenge.slide =>
                            _SlideToStop(strings: s, onDone: _dismiss),
                          DismissChallenge.hold3Sec =>
                            _HoldToStop(strings: s, onDone: _dismiss),
                          DismissChallenge.quickMath =>
                            _MathToStop(strings: s, onDone: _dismiss),
                        },
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ring from the app icon, filling up with the seconds.
class _ClockDial extends StatelessWidget {
  final DateTime now;
  final AppStrings strings;

  const _ClockDial({required this.now, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox.square(
      dimension: 248,
      child: CustomPaint(
        painter: _DialPainter(
          progress: (now.second + 1) / 60,
          track: context.palette.surfaceHigh,
        ),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  DateTimeUtils.formatTime(now),
                  style: AppTheme.tabularDigits(
                    text.displayMedium!.copyWith(fontSize: 64),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  DateTimeUtils.formatLongDate(now, strings),
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  static const _stroke = 10.0;
  final double progress;
  final Color track;

  const _DialPainter({required this.progress, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = track);
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * progress,
      false,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [AppColors.catWork, AppColors.catStudy],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.progress != progress || old.track != track;
}

class _SlideToStop extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onDone;

  const _SlideToStop({required this.strings, required this.onDone});

  @override
  State<_SlideToStop> createState() => _SlideToStopState();
}

class _SlideToStopState extends State<_SlideToStop> {
  static const _height = 64.0;
  static const _pad = 6.0;
  static const _thumb = _height - _pad * 2;
  double _progress = 0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: widget.strings.stopAlarm,
      onTap: widget.onDone,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final travel = max(1.0, constraints.maxWidth - _height);
          return GestureDetector(
            onHorizontalDragStart: (_) => setState(() => _dragging = true),
            onHorizontalDragUpdate: (d) => setState(
              () => _progress = (_progress + d.delta.dx / travel).clamp(0, 1),
            ),
            onHorizontalDragEnd: (_) {
              if (_progress > 0.8) {
                widget.onDone();
              } else {
                setState(() {
                  _dragging = false;
                  _progress = 0;
                });
              }
            },
            child: Container(
              width: double.infinity,
              height: _height,
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(_height / 2),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _height),
                    child: Opacity(
                      opacity: 1 - _progress,
                      child: Text(
                        widget.strings.slideToDismiss,
                        style: text.titleMedium,
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: _dragging
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    left: _pad + _progress * travel,
                    child: Container(
                      width: _thumb,
                      height: _thumb,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.accent,
                      ),
                      child: Icon(
                        Icons.alarm_off_rounded,
                        color: p.onAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HoldToStop extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onDone;

  const _HoldToStop({required this.strings, required this.onDone});

  @override
  State<_HoldToStop> createState() => _HoldToStopState();
}

class _HoldToStopState extends State<_HoldToStop>
    with SingleTickerProviderStateMixin {
  late final _hold = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
    reverseDuration: const Duration(milliseconds: 250),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _release() {
    if (!_hold.isCompleted) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: widget.strings.stopAlarm,
      onTap: widget.onDone,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) {
          HapticFeedback.selectionClick();
          _hold.forward();
        },
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: SizedBox(
            height: 64,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _hold,
              builder: (context, child) => Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(child: ColoredBox(color: p.surfaceHigh)),
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _hold.value,
                      child: ColoredBox(color: p.accentSoft),
                    ),
                  ),
                  child!,
                ],
              ),
              child: Text(
                widget.strings.holdToDismiss,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MathToStop extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onDone;

  const _MathToStop({required this.strings, required this.onDone});

  @override
  State<_MathToStop> createState() => _MathToStopState();
}

class _MathToStopState extends State<_MathToStop> {
  final _answer = TextEditingController();
  late final int _a;
  late final int _b;
  late final bool _add;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    final random = Random();
    final x = 12 + random.nextInt(25);
    final y = 7 + random.nextInt(18);
    _a = max(x, y);
    _b = min(x, y);
    _add = random.nextBool();
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _check() {
    if (int.tryParse(_answer.text.trim()) == (_add ? _a + _b : _a - _b)) {
      widget.onDone();
    } else {
      HapticFeedback.vibrate();
      _answer.clear();
      setState(() => _wrong = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(s.solveToDismiss, style: text.bodyMedium),
        const SizedBox(height: 8),
        Text(
          '$_a ${_add ? '+' : '−'} $_b',
          style: AppTheme.tabularDigits(text.headlineMedium!),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _answer,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.center,
                style: text.titleLarge,
                onSubmitted: (_) => _check(),
                decoration:
                    InputDecoration(errorText: _wrong ? s.wrongAnswer : null),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: _check,
                child: Text(s.confirmAnswer),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
