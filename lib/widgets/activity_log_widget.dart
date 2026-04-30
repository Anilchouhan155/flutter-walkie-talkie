import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/activity_log.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

/// Displays the last 10 activity log entries for the flat.
class ActivityLogWidget extends ConsumerWidget {
  const ActivityLogWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(activityLogsProvider);

    return logsAsync.when(
      data: (logs) {
        if (logs.isEmpty) {
          return _EmptyLog();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionHeader(),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.border),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: logs.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                itemBuilder: (context, index) => _LogEntry(log: logs[index]),
              ),
            ),
          ],
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Error loading logs: $e',
            style: const TextStyle(color: AppTheme.danger)),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Icon(Icons.history_rounded, size: 18, color: AppTheme.textSecondary),
        SizedBox(width: 6),
        Text(
          'Activity',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _LogEntry extends StatelessWidget {
  final ActivityLog log;

  const _LogEntry({required this.log});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Status dot
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: log.isOn ? AppTheme.acOn : AppTheme.acOff,
            ),
          ),
          const SizedBox(width: 12),

          // Text
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textPrimary,
                ),
                children: [
                  TextSpan(
                    text: log.updatedByName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: log.isOn ? ' turned on ' : ' turned off ',
                  ),
                  TextSpan(
                    text: log.roomName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Timestamp
          Text(
            _formatTime(log.updatedAt),
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';

    // Convert to IST (Asia/Kolkata = UTC+5:30)
    final ist = dt.toUtc().add(const Duration(hours: 5, minutes: 30));
    final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final logDay = DateTime(ist.year, ist.month, ist.day);

    final timeStr = DateFormat('h:mm a').format(ist);

    if (logDay == today) {
      return 'Today $timeStr';
    } else if (logDay == yesterday) {
      return 'Yesterday $timeStr';
    } else {
      return DateFormat('d MMM').format(ist) + ' $timeStr';
    }
  }
}

class _EmptyLog extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: const [
          Icon(Icons.history_rounded, size: 32, color: AppTheme.textMuted),
          SizedBox(height: 8),
          Text(
            'No activity yet',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
