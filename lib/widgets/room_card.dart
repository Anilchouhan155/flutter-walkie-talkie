import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room_state.dart';
import '../providers/app_providers.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'live_timer.dart';

/// A card displaying the status of a single AC room.
///
/// - Shows room name, ON/OFF status, who turned it on, and a live timer.
/// - Users can only toggle their OWN room.
/// - Other rooms show a disabled "Not Your Room" state.
class RoomCard extends ConsumerWidget {
  final RoomState room;

  const RoomCard({super.key, required this.room});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    final isMyRoom = profile?.room == room.roomName;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: room.isOn ? AppTheme.acOnLight : AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: room.isOn ? AppTheme.acOn.withOpacity(0.4) : AppTheme.border,
          width: room.isOn ? 1.5 : 1,
        ),
        boxShadow: room.isOn
            ? [
                BoxShadow(
                  color: AppTheme.acOn.withOpacity(0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                )
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                // Room icon
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: room.isOn
                        ? AppTheme.acOn.withOpacity(0.15)
                        : AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.ac_unit_rounded,
                    color: room.isOn ? AppTheme.acOn : AppTheme.textMuted,
                    size: 22,
                  ),
                ),
                const Spacer(),
                // Status badge
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: room.isOn ? AppTheme.acOn : AppTheme.border,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    room.isOn ? 'ON' : 'OFF',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: room.isOn ? Colors.white : AppTheme.textSecondary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Room name
            Text(
              room.roomName,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),

            // Status info
            if (room.isOn && room.updatedByName.isNotEmpty)
              Text(
                'On by ${room.updatedByName}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            else
              const Text(
                'AC is off',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),

            // Live timer
            if (room.isOn && room.updatedAt != null) ...[
              const SizedBox(height: 6),
              LiveTimer(startTime: room.updatedAt!),
            ],

            const Spacer(),

            // Toggle button or "Not your room"
            if (isMyRoom)
              _ToggleButton(room: room)
            else
              const _NotYourRoom(),
          ],
        ),
      ),
    );
  }
}

class _ToggleButton extends ConsumerWidget {
  final RoomState room;

  const _ToggleButton({required this.room});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    final firestoreService = ref.read(firestoreServiceProvider);
    final soundService = ref.read(soundServiceProvider);

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: room.isOn ? AppTheme.danger : AppTheme.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        onPressed: () async {
          if (profile == null) return;
          final newStatus = !room.isOn;

          try {
            await firestoreService.updateRoom(
              flatId: profile.flatId,
              roomName: room.roomName,
              isOn: newStatus,
              uid: profile.uid,
              userName: profile.name,
            );
            if (newStatus) {
              await soundService.playAcOn();
            } else {
              await soundService.playAcOff();
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Failed to update: $e')),
              );
            }
          }
        },
        child: Text(
          room.isOn ? 'Turn Off' : 'Turn On',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
    );
  }
}

class _NotYourRoom extends StatelessWidget {
  const _NotYourRoom();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Text(
        'Not Your Room',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppTheme.textMuted,
        ),
      ),
    );
  }
}
