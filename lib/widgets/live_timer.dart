import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Displays a live, counting-up timer from [startTime] to now.
///
/// Updates every second. Used on room cards to show how long the AC has
/// been running.
class LiveTimer extends StatefulWidget {
  final DateTime startTime;
  final TextStyle? style;

  const LiveTimer({
    super.key,
    required this.startTime,
    this.style,
  });

  @override
  State<LiveTimer> createState() => _LiveTimerState();
}

class _LiveTimerState extends State<LiveTimer> {
  late Timer _timer;
  late Duration _elapsed;

  @override
  void initState() {
    super.initState();
    _elapsed = DateTime.now().difference(widget.startTime);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsed = DateTime.now().difference(widget.startTime);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _format(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _format(_elapsed),
      style: widget.style ??
          const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.acOn,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
    );
  }
}
