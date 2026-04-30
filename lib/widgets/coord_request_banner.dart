import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/coord_request.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

/// Banner shown when a flatmate has turned on their AC and is asking if
/// the current user wants to coordinate (i.e., turn off their own AC).
class CoordRequestBanner extends ConsumerWidget {
  const CoordRequestBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(incomingRequestsProvider);
    final profile = ref.watch(userProfileProvider).value;
    final rooms = ref.watch(roomsProvider).value ?? [];

    // Only show if the user's AC is on AND there is an incoming request
    if (requests.isEmpty || profile == null) return const SizedBox.shrink();

    final myRoom = rooms.where((r) => r.roomName == profile.room).firstOrNull;
    if (myRoom == null || !myRoom.isOn) return const SizedBox.shrink();

    // Show the first request
    final request = requests.first;
    return _Banner(request: request);
  }
}

class _Banner extends ConsumerWidget {
  final CoordRequest request;

  const _Banner({required this.request});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    final firestoreService = ref.read(firestoreServiceProvider);
    final soundService = ref.read(soundServiceProvider);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.warningLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.warning.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.handshake_rounded,
                  size: 20, color: AppTheme.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${request.fromName} just turned on AC in ${request.fromRoom}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Want to turn off your AC to save power?',
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // Turn off my AC
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.warning,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (profile == null) return;
                    try {
                      await firestoreService.updateRoom(
                        flatId: profile.flatId,
                        roomName: profile.room,
                        isOn: false,
                        uid: profile.uid,
                        userName: profile.name,
                      );
                      await soundService.playAcOff();
                      await firestoreService.deleteCoordRequest(
                          profile.flatId, request.id);
                    } catch (e) {
                      debugPrint('CoordBanner: $e');
                    }
                  },
                  child: const Text('Turn Off Mine',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              // Keep mine on
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textSecondary,
                    side: const BorderSide(color: AppTheme.border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (profile == null) return;
                    await firestoreService.deleteCoordRequest(
                        profile.flatId, request.id);
                  },
                  child: const Text('Keep Mine On',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
