import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/firestore_service.dart';
import '../services/sound_service.dart';
import '../services/walkie_talkie_service.dart';
import '../theme/app_theme.dart';

/// The Walkie-Talkie panel shown on the Home screen.
///
/// Features:
/// - Live/Away status toggle
/// - Shows online peers with their availability
/// - PTT (Push-to-Talk) button
/// - Annoy button (shown when all peers are Away)
/// - Ting-ting sound on incoming ping
class WalkieTalkieWidget extends ConsumerStatefulWidget {
  const WalkieTalkieWidget({super.key});

  @override
  ConsumerState<WalkieTalkieWidget> createState() =>
      _WalkieTalkieWidgetState();
}

class _WalkieTalkieWidgetState extends ConsumerState<WalkieTalkieWidget> {
  bool _isAvailable = true;
  String? _lastPingTs;
  StreamSubscription? _pingSub;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    // Watch for pings and play ting-ting sound
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchPings());
  }

  void _watchPings() {
    final profile = ref.read(userProfileProvider).value;
    if (profile == null) return;

    final stream = ref.read(firestoreServiceProvider).walkiePingStream(profile.flatId);
    _pingSub = stream.listen((data) {
      if (data == null) return;
      final ts = data['ts']?.toString() ?? '';
      if (ts != _lastPingTs && data['from'] != profile.uid) {
        _lastPingTs = ts;
        ref.read(soundServiceProvider).playTingTing();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${data['fromName']} pinged you!'),
              duration: const Duration(seconds: 2),
              backgroundColor: AppTheme.primary,
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _pingSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;
    final walkieService = ref.watch(walkieTalkieServiceProvider);
    final statusesAsync = ref.watch(walkieStatusesProvider);
    final talkingAsync = ref.watch(walkieTalkingProvider);
    final firestoreService = ref.read(firestoreServiceProvider);

    final statuses =
        (statusesAsync.value ?? {}).cast<String, dynamic>();
    final talking = talkingAsync.value;

    // List of peers (not the current user)
    final peers = statuses.entries
        .where((e) => e.key != profile?.uid)
        .map((e) => MapEntry(e.key, e.value as Map<String, dynamic>))
        .toList();

    final allPeersAway = peers.isNotEmpty &&
        peers.every((e) => e.value['available'] == false);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          // Header
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: walkieService.isConnected
                          ? AppTheme.primary.withOpacity(0.1)
                          : AppTheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.radio_rounded,
                      size: 20,
                      color: walkieService.isConnected
                          ? AppTheme.primary
                          : AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Walkie-Talkie',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        walkieService.isConnected
                            ? '${peers.length} peer${peers.length == 1 ? '' : 's'} online'
                            : walkieService.error ?? 'Connecting...',
                        style: TextStyle(
                          fontSize: 12,
                          color: walkieService.isConnected
                              ? AppTheme.textSecondary
                              : AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Available toggle
                  _AvailabilityChip(
                    isAvailable: _isAvailable,
                    onToggle: (val) async {
                      setState(() => _isAvailable = val);
                      if (profile == null) return;
                      await firestoreService.setWalkieStatus(
                        flatId: profile.flatId,
                        uid: profile.uid,
                        available: val,
                        name: profile.name,
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.textMuted,
                  ),
                ],
              ),
            ),
          ),

          // Expanded content
          if (_isExpanded) ...[
            const Divider(height: 1, indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Currently talking
                  if (talking != null) ...[
                    _TalkingBanner(name: talking['name'] as String? ?? ''),
                    const SizedBox(height: 12),
                  ],

                  // Peer list
                  if (peers.isNotEmpty) ...[
                    ...peers.map((e) => _PeerRow(
                          uid: e.key,
                          name: e.value['name'] as String? ?? 'Unknown',
                          available: e.value['available'] as bool? ?? false,
                        )),
                    const SizedBox(height: 12),
                  ],

                  // PTT button
                  _PttButton(
                    service: walkieService,
                    profile: profile,
                    firestoreService: firestoreService,
                  ),

                  // Annoy button
                  if (allPeersAway) ...[
                    const SizedBox(height: 10),
                    _AnnoyButton(
                      profile: profile,
                      firestoreService: firestoreService,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AvailabilityChip extends StatelessWidget {
  final bool isAvailable;
  final ValueChanged<bool> onToggle;

  const _AvailabilityChip(
      {required this.isAvailable, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onToggle(!isAvailable),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isAvailable
              ? AppTheme.acOnLight
              : AppTheme.warningLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isAvailable
                ? AppTheme.acOn.withOpacity(0.3)
                : AppTheme.warning.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isAvailable ? AppTheme.acOn : AppTheme.warning,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              isAvailable ? 'Live' : 'Away',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isAvailable ? AppTheme.acOn : AppTheme.warning,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TalkingBanner extends StatelessWidget {
  final String name;

  const _TalkingBanner({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.mic_rounded, size: 16, color: AppTheme.primary),
          const SizedBox(width: 6),
          Text(
            '$name is speaking...',
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PeerRow extends StatelessWidget {
  final String uid;
  final String name;
  final bool available;

  const _PeerRow(
      {required this.uid, required this.name, required this.available});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: available ? AppTheme.acOn : AppTheme.warning,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            name,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            available ? 'Live' : 'Away',
            style: TextStyle(
              fontSize: 12,
              color: available ? AppTheme.acOn : AppTheme.warning,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PttButton extends StatefulWidget {
  final WalkieTalkieService service;
  final dynamic profile;
  final FirestoreService firestoreService;

  const _PttButton({
    required this.service,
    required this.profile,
    required this.firestoreService,
  });

  @override
  State<_PttButton> createState() => _PttButtonState();
}

class _PttButtonState extends State<_PttButton> {
  bool _pressing = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) async {
        setState(() => _pressing = true);
        await widget.service.startPtt();
        if (widget.profile != null) {
          await widget.firestoreService.setWalkieTalking(
            widget.profile.flatId,
            widget.profile.uid,
            widget.profile.name,
          );
        }
      },
      onTapUp: (_) async {
        setState(() => _pressing = false);
        await widget.service.stopPtt();
        if (widget.profile != null) {
          await widget.firestoreService.clearWalkieTalking(
              widget.profile.flatId);
        }
      },
      onTapCancel: () async {
        setState(() => _pressing = false);
        await widget.service.stopPtt();
        if (widget.profile != null) {
          await widget.firestoreService.clearWalkieTalking(
              widget.profile.flatId);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          color: _pressing ? AppTheme.danger : AppTheme.primary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _pressing
              ? [
                  BoxShadow(
                    color: AppTheme.danger.withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _pressing ? Icons.mic_rounded : Icons.mic_none_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              _pressing ? 'Release to Stop' : 'Hold to Talk',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnnoyButton extends StatefulWidget {
  final dynamic profile;
  final FirestoreService firestoreService;

  const _AnnoyButton(
      {required this.profile, required this.firestoreService});

  @override
  State<_AnnoyButton> createState() => _AnnoyButtonState();
}

class _AnnoyButtonState extends State<_AnnoyButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.warning,
          side: BorderSide(color: AppTheme.warning.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: const Text('😤', style: TextStyle(fontSize: 16)),
        label: const Text(
          'Annoy Them',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        onPressed: _loading
            ? null
            : () async {
                if (widget.profile == null) return;
                setState(() => _loading = true);
                try {
                  await widget.firestoreService.sendPing(
                    widget.profile.flatId,
                    widget.profile.uid,
                    WalkieTalkieService.randomAnnoyText(),
                  );
                } finally {
                  if (mounted) setState(() => _loading = false);
                }
              },
      ),
    );
  }
}
