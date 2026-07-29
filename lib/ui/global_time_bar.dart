import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/calendar_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../core/time_axis.dart';

class GlobalTimeBar extends StatelessWidget {
  const GlobalTimeBar({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 920;
            final controls = _TimeControls(controller: controller);
            final dial = TimeAxisDial(controller: controller);
            return DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(
                      context,
                    ).colorScheme.outline.withValues(alpha: 0.32),
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal ? 14 : 10,
                  horizontal ? 6 : 5,
                  horizontal ? 14 : 10,
                  horizontal ? 6 : 2,
                ),
                child: horizontal
                    ? Row(
                        children: [
                          SizedBox(width: 390, child: controls),
                          const SizedBox(width: 14),
                          Expanded(child: dial),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [controls, const SizedBox(height: 1), dial],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimeControls extends StatelessWidget {
  const _TimeControls({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final selected = controller.selected;
    final timezone = controller.place.timezone;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 440;
        final timezoneText =
            'UTC${timezone >= 0 ? '+' : ''}${_compactNumber(timezone)}';
        return Row(
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 11),
              ),
              onPressed: controller.useRealtime,
              icon: Icon(
                controller.isRealtime
                    ? Icons.sensors_rounded
                    : Icons.travel_explore_rounded,
                size: 16,
              ),
              label: Text(
                controller.isRealtime
                    ? context.l10n.mode_realtime
                    : context.l10n.mode_expected,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Semantics(
                button: true,
                label: context.l10n.select_date_time,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => _showDateTimeEditor(context, controller),
                  child: Text(
                    compact
                        ? '${_dateTime(selected)} · $timezoneText'
                        : _dateTime(selected),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 7),
              Tooltip(
                message: context.l10n.timezone_title,
                child: Container(
                  height: 36,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    timezoneText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class TimeAxisDial extends StatefulWidget {
  const TimeAxisDial({super.key, required this.controller});

  final AppController controller;

  @override
  State<TimeAxisDial> createState() => _TimeAxisDialState();
}

class _TimeAxisDialState extends State<TimeAxisDial> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'global-time-axis');
  int? _updateFrameCallbackId;
  int? _pointer;
  double _startX = 0;
  AstroDateTime? _startDate;
  AstroDateTime? _preview;
  AstroDateTime? _pending;
  int? _lastHapticBoundary;

  int get _visibleMinutes =>
      MediaQuery.sizeOf(context).width >= 760 ? 1440 : 720;

  @override
  void dispose() {
    final callbackId = _updateFrameCallbackId;
    if (callbackId != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(callbackId);
    }
    _focusNode.dispose();
    super.dispose();
  }

  void _begin(PointerDownEvent event) {
    if (_pointer != null) return;
    _focusNode.requestFocus();
    _pointer = event.pointer;
    _startX = event.localPosition.dx;
    _startDate = widget.controller.selected;
    _preview = _startDate;
    _lastHapticBoundary = timeAxisHapticBoundary(_startDate!);
  }

  void _move(PointerMoveEvent event, double width) {
    if (_pointer != event.pointer || _startDate == null) return;
    final next = timeAxisDateFromDrag(
      start: _startDate!,
      horizontalDelta: event.localPosition.dx - _startX,
      width: width,
      visibleMinutes: _visibleMinutes,
    );
    if (_preview != null &&
        _preview!.year == next.year &&
        _preview!.month == next.month &&
        _preview!.day == next.day &&
        _preview!.hour == next.hour &&
        _preview!.minute == next.minute) {
      return;
    }
    final boundary = timeAxisHapticBoundary(next);
    if (boundary != _lastHapticBoundary) {
      final changedDay =
          _preview != null &&
          (_preview!.year != next.year ||
              _preview!.month != next.month ||
              _preview!.day != next.day);
      _lastHapticBoundary = boundary;
      unawaited(
        changedDay
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.selectionClick(),
      );
    }
    setState(() => _preview = next);
    _pending = next;
    _updateFrameCallbackId ??= SchedulerBinding.instance.scheduleFrameCallback(
      _handleUpdateFrame,
    );
  }

  void _handleUpdateFrame(Duration _) {
    _updateFrameCallbackId = null;
    _flushPending();
  }

  void _flushPending() {
    final next = _pending;
    _pending = null;
    if (next != null) widget.controller.selectDate(next);
  }

  void _end(PointerEvent event) {
    if (_pointer != event.pointer) return;
    final callbackId = _updateFrameCallbackId;
    if (callbackId != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(callbackId);
      _updateFrameCallbackId = null;
    }
    _flushPending();
    _pointer = null;
    _startDate = null;
    setState(() => _preview = null);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    var minutes = 0;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      minutes = -1;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      minutes = 1;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      minutes = 60;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      minutes = -60;
    } else {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isShiftPressed) minutes *= 60;
    widget.controller.selectDate(
      clampSupportedDateTime(
        widget.controller.selected.add(Duration(minutes: minutes)),
      ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final active = _preview ?? widget.controller.selected;
    return Semantics(
      label: context.l10n.global_time_axis,
      value: _dateTime(active),
      increasedValue: _dateTime(
        clampSupportedDateTime(active.add(const Duration(minutes: 1))),
      ),
      decreasedValue: _dateTime(
        clampSupportedDateTime(active.add(const Duration(minutes: -1))),
      ),
      slider: true,
      onIncrease: () => widget.controller.selectDate(
        clampSupportedDateTime(active.add(const Duration(minutes: 1))),
      ),
      onDecrease: () => widget.controller.selectDate(
        clampSupportedDateTime(active.add(const Duration(minutes: -1))),
      ),
      child: Focus(
        focusNode: _focusNode,
        onKeyEvent: _handleKey,
        child: LayoutBuilder(
          builder: (context, constraints) => Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _begin,
            onPointerMove: (event) => _move(event, constraints.maxWidth),
            onPointerUp: _end,
            onPointerCancel: _end,
            child: RepaintBoundary(
              child: SizedBox(
                height: 44,
                width: double.infinity,
                child: CustomPaint(
                  painter: _TimeAxisPainter(
                    selected: active,
                    visibleMinutes: _visibleMinutes,
                    accent: Theme.of(context).colorScheme.primary,
                    lineColor: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeAxisPainter extends CustomPainter {
  const _TimeAxisPainter({
    required this.selected,
    required this.visibleMinutes,
    required this.accent,
    required this.lineColor,
  });

  final AstroDateTime selected;
  final int visibleMinutes;
  final Color accent;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final baseline = size.height - 4;
    canvas.drawLine(
      Offset(0, baseline),
      Offset(size.width, baseline),
      Paint()
        ..color = lineColor.withValues(alpha: 0.18)
        ..strokeWidth = 1,
    );

    final ticks = buildTimeAxisTicks(selected, visibleMinutes: visibleMinutes);
    for (final tick in ticks) {
      final x =
          size.width / 2 + tick.offsetMinutes / visibleMinutes * size.width;
      if (x < -24 || x > size.width + 24) continue;
      final length = switch (tick.level) {
        TimeAxisTickLevel.minor => 6.0,
        TimeAxisTickLevel.medium => 9.0,
        TimeAxisTickLevel.major => 14.0,
        TimeAxisTickLevel.midnight => 19.0,
      };
      final alpha = switch (tick.level) {
        TimeAxisTickLevel.minor => 0.25,
        TimeAxisTickLevel.medium => 0.42,
        TimeAxisTickLevel.major => 0.72,
        TimeAxisTickLevel.midnight => 0.95,
      };
      canvas.drawLine(
        Offset(x, baseline),
        Offset(x, baseline - length),
        Paint()
          ..color = lineColor.withValues(alpha: alpha)
          ..strokeWidth = tick.level == TimeAxisTickLevel.midnight ? 2 : 1.2
          ..strokeCap = StrokeCap.round,
      );
      if (tick.level == TimeAxisTickLevel.major ||
          tick.level == TimeAxisTickLevel.midnight) {
        final label = tick.level == TimeAxisTickLevel.midnight
            ? '${tick.dateTime.month}/${tick.dateTime.day}'
            : tick.dateTime.hour.toString().padLeft(2, '0');
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: lineColor.withValues(alpha: 0.58),
              fontSize: 9,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          Offset(
            x - painter.width / 2,
            (baseline - length - 12).clamp(0.0, size.height),
          ),
        );
      }
    }

    final pointerX = size.width / 2;
    canvas.drawLine(
      Offset(pointerX, 3),
      Offset(pointerX, baseline + 2),
      Paint()
        ..color = accent.withValues(alpha: 0.22)
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawLine(
      Offset(pointerX, 3),
      Offset(pointerX, baseline + 2),
      Paint()
        ..color = accent
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    final time = TextPainter(
      text: TextSpan(
        text: _time(selected),
        style: TextStyle(
          color: accent,
          fontSize: 12,
          fontWeight: FontWeight.w900,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    time.paint(canvas, Offset(pointerX + 8, 0));
  }

  @override
  bool shouldRepaint(_TimeAxisPainter oldDelegate) =>
      oldDelegate.selected.toJ2000() != selected.toJ2000() ||
      oldDelegate.visibleMinutes != visibleMinutes ||
      oldDelegate.accent != accent ||
      oldDelegate.lineColor != lineColor;
}

Future<void> _showDateTimeEditor(
  BuildContext context,
  AppController controller,
) async {
  final editor = _DateTimeEditor(
    initial: controller.selected,
    initialTimezone: controller.place.timezone,
  );
  final _DateTimeEditorResult? result;
  if (MediaQuery.sizeOf(context).width < 600) {
    result = await showModalBottomSheet<_DateTimeEditorResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            bottom: MediaQuery.viewInsetsOf(context).bottom + 18,
          ),
          child: editor,
        ),
      ),
    );
  } else {
    result = await showDialog<_DateTimeEditorResult>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.select_date_time),
        content: SizedBox(width: 470, child: editor),
      ),
    );
  }
  if (result == null) return;
  if (result.timezone != controller.place.timezone) {
    controller.setTimezone(result.timezone);
  }
  controller.selectDate(result.dateTime);
}

class _DateTimeEditorResult {
  const _DateTimeEditorResult({required this.dateTime, required this.timezone});

  final AstroDateTime dateTime;
  final double timezone;
}

class _DateTimeEditor extends StatefulWidget {
  const _DateTimeEditor({required this.initial, required this.initialTimezone});

  final AstroDateTime initial;
  final double initialTimezone;

  @override
  State<_DateTimeEditor> createState() => _DateTimeEditorState();
}

class _DateTimeEditorState extends State<_DateTimeEditor> {
  late final List<TextEditingController> _controllers;
  late final TextEditingController _timezoneController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controllers = [
      TextEditingController(text: '${widget.initial.year}'),
      TextEditingController(text: '${widget.initial.month}'),
      TextEditingController(text: '${widget.initial.day}'),
      TextEditingController(text: '${widget.initial.hour}'),
      TextEditingController(text: '${widget.initial.minute}'),
    ];
    _timezoneController = TextEditingController(
      text: _compactNumber(widget.initialTimezone),
    );
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _timezoneController.dispose();
    super.dispose();
  }

  void _submit() {
    final values = _controllers
        .map((controller) => int.tryParse(controller.text))
        .toList();
    if (values.any((value) => value == null)) {
      setState(() => _error = context.l10n.invalid_date_time);
      return;
    }
    final timezone = double.tryParse(_timezoneController.text);
    if (timezone == null || timezone < -12 || timezone > 14) {
      setState(() => _error = context.l10n.error_timezone_range);
      return;
    }
    final [year, month, day, hour, minute] = values.cast<int>();
    if (year < minimumSupportedYear ||
        year > maximumSupportedYear ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31 ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      setState(() => _error = context.l10n.invalid_date_time);
      return;
    }
    final candidate = AstroDateTime(year, month, day, hour, minute);
    final roundTrip = AstroDateTime.fromJ2000(candidate.toJ2000());
    if (roundTrip.year != year ||
        roundTrip.month != month ||
        roundTrip.day != day ||
        roundTrip.hour != hour ||
        roundTrip.minute != minute) {
      setState(() => _error = context.l10n.invalid_date_time);
      return;
    }
    Navigator.of(
      context,
    ).pop(_DateTimeEditorResult(dateTime: candidate, timezone: timezone));
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required int flex,
    bool signed = false,
    bool decimal = false,
    bool isLast = false,
    String? prefixText,
  }) {
    return Expanded(
      flex: flex,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.numberWithOptions(
          signed: signed,
          decimal: decimal,
        ),
        inputFormatters: [
          if (decimal)
            FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*'))
          else if (signed)
            FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))
          else
            FilteringTextInputFormatter.digitsOnly,
        ],
        textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: isLast ? (_) => _submit() : null,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        decoration: InputDecoration(
          labelText: label,
          prefixText: prefixText,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 13,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (MediaQuery.sizeOf(context).width < 600) ...[
          Text(
            context.l10n.select_date_time,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
        ],
        Text(context.l10n.astro_year_hint),
        const SizedBox(height: 14),
        Row(
          children: [
            _field(
              controller: _controllers[0],
              label: context.l10n.year_label,
              flex: 2,
              signed: true,
            ),
            const SizedBox(width: 8),
            _field(
              controller: _controllers[1],
              label: context.l10n.month_label,
              flex: 1,
            ),
            const SizedBox(width: 8),
            _field(
              controller: _controllers[2],
              label: context.l10n.day_label,
              flex: 1,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _field(
              controller: _controllers[3],
              label: context.l10n.hour_label,
              flex: 1,
            ),
            const SizedBox(width: 8),
            _field(
              controller: _controllers[4],
              label: context.l10n.minute_label,
              flex: 1,
            ),
            const SizedBox(width: 8),
            _field(
              controller: _timezoneController,
              label: context.l10n.timezone_title,
              flex: 2,
              signed: true,
              decimal: true,
              isLast: true,
              prefixText: 'UTC ',
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 17,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.cancel),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _submit, child: Text(context.l10n.confirm)),
          ],
        ),
      ],
    );
  }
}

String _dateTime(AstroDateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}  ${_time(value)}';

String _time(AstroDateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

String _compactNumber(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';
