import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

/// Shows a warning banner with countdown when 2+ ACs have been on for 5+ minutes.
///
/// The banner appears after [kHighLoadTriggerMinutes] minutes and shows a
/// [kHighLoadCountdownMinutes]-minute countdown suggesting users coordinate.
class HighLoadBanner extends ConsumerStatefulWidget {
  const HighLoadBanner({super.key});

  @override
  ConsumerState<HighLoadBanner> createState() => _HighLoadBannerState();
}

class _HighLoadBannerState extends ConsumerState<HighLoadBanner> {
  Timer? _ticker;
  Duration _remaining = Duration(minutes: kHighLoadCountdownMinutes);
  bool _triggered = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateState();
    });
  }

  void _updateState() {
    if (!mounted) return;
    final highLoadStart = ref.read(highLoadStartProvider);
    final acCount = ref.read(acOnCountProvider);

    if (highLoadStart == null || acCount < kHighLoadThreshold) {
      if (_triggered) {
        setState(() {
          _triggered = false;
          _dismissed = false;
        });
      }
      return;
    }

    final elapsed = DateTime.now().difference(highLoadStart);

    // Only show after trigger delay
    if (elapsed.inMinutes < kHighLoadTriggerMinutes) {
      if (_triggered) {
        setState(() {
          _triggered = false;
          _dismissed = false;
        });
      }
      return;
    }

    // Calculate remaining countdown from the moment the trigger fired
    final countdownStart = highLoadStart
        .add(Duration(minutes: kHighLoadTriggerMinutes));
    final countdownEnd = countdownStart
        .add(Duration(minutes: kHighLoadCountdownMinutes));
    final now = DateTime.now();

    if (now.isAfter(countdownEnd)) {
      // Countdown expired - hide
      if (_triggered) {
        setState(() {
          _triggered = false;
          _dismissed = false;
        });
      }
      return;
    }

    final remaining = countdownEnd.difference(now);

    if (!_dismissed) {
      setState(() {
        _triggered = true;
        _remaining = remaining;
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Trigger the watcher
    ref.watch(highLoadWatcherProvider);

    if (!_triggered || _dismissed) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.dangerLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.bolt_rounded, color: AppTheme.danger, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'High Load Alert',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.danger,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '2+ ACs running. Consider turning one off.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.danger.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _formatDuration(_remaining),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.danger,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () => setState(() => _dismissed = true),
                child: const Text(
                  'Dismiss',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
