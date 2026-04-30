import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_log_widget.dart';
import '../widgets/coord_request_banner.dart';
import '../widgets/high_load_banner.dart';
import '../widgets/room_card.dart';
import '../widgets/walkie_talkie_widget.dart';

/// Main home screen showing:
/// - Header with flat info and active AC count
/// - Room cards grid
/// - Coordination request banner
/// - High-load warning banner
/// - Walkie-Talkie widget
/// - Activity log
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final roomsAsync = ref.watch(roomsProvider);
    final acCount = ref.watch(acOnCountProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _HomeAppBar(acCount: acCount),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () async {
              // Firestore streams auto-refresh; this is a no-op pull-to-refresh
              await Future.delayed(const Duration(milliseconds: 500));
            },
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // Flat info header card
                      _FlatInfoCard(
                          flatId: profile.flatId,
                          myRoom: profile.room,
                          acCount: acCount),
                      const SizedBox(height: 16),

                      // Coord request banner
                      const CoordRequestBanner(),

                      // High-load banner
                      const HighLoadBanner(),

                      // Room cards grid
                      roomsAsync.when(
                        data: (rooms) => _RoomsGrid(rooms: rooms),
                        loading: () => const _RoomsGridSkeleton(),
                        error: (e, _) => Text('Error: $e',
                            style:
                                const TextStyle(color: AppTheme.danger)),
                      ),
                      const SizedBox(height: 20),

                      // Walkie-Talkie
                      const WalkieTalkieWidget(),
                      const SizedBox(height: 20),

                      // Activity log
                      const ActivityLogWidget(),
                      const SizedBox(height: 8),
                    ]),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text('Error: $e',
              style: const TextStyle(color: AppTheme.danger)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// AppBar
// ---------------------------------------------------------------------------
class _HomeAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final int acCount;

  const _HomeAppBar({required this.acCount});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppBar(
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primary, AppTheme.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.ac_unit_rounded,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          const Text('AC Sync'),
        ],
      ),
      actions: [
        if (acCount > 0)
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.acOnLight,
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: AppTheme.acOn.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: AppTheme.acOn),
                ),
                const SizedBox(width: 5),
                Text(
                  '$acCount AC on',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.acOn,
                  ),
                ),
              ],
            ),
          ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => context.push('/settings'),
          tooltip: 'Settings',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Flat info card
// ---------------------------------------------------------------------------
class _FlatInfoCard extends StatelessWidget {
  final String flatId;
  final String myRoom;
  final int acCount;

  const _FlatInfoCard({
    required this.flatId,
    required this.myRoom,
    required this.acCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primary, Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Flat $flatId',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your room: $myRoom',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withOpacity(0.85),
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$acCount',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'AC${acCount == 1 ? '' : 's'} on',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withOpacity(0.85),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Rooms grid
// ---------------------------------------------------------------------------
class _RoomsGrid extends StatelessWidget {
  final List rooms;

  const _RoomsGrid({required this.rooms});

  @override
  Widget build(BuildContext context) {
    if (rooms.isEmpty) {
      return const _EmptyRooms();
    }
    final crossCount = rooms.length == 2 ? 2 : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemCount: rooms.length,
      itemBuilder: (context, index) => RoomCard(room: rooms[index]),
    );
  }
}

class _EmptyRooms extends StatelessWidget {
  const _EmptyRooms();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.ac_unit_rounded, size: 40, color: AppTheme.textMuted),
          SizedBox(height: 12),
          Text(
            'No rooms yet',
            style: TextStyle(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 15),
          ),
          SizedBox(height: 4),
          Text(
            'Rooms will appear here when flatmates join.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _RoomsGridSkeleton extends StatelessWidget {
  const _RoomsGridSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemCount: 2,
      itemBuilder: (context, index) => Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    );
  }
}
