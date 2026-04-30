import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants.dart';
import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

/// Two-step onboarding screen.
///
/// Step 1: Enter flat number, choose flat type (2 BHK / 3 BHK).
/// Step 2: Enter your name, pick your room.
///
/// On completion, saves to Firestore /users/{uid} and /flats/{flatId}.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _step = 0; // 0-indexed; 0 = step 1, 1 = step 2

  // Step 1
  final _flatController = TextEditingController();
  String _flatType = '2 BHK';

  // Step 2
  final _nameController = TextEditingController();
  String? _selectedRoom;

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _pageController.dispose();
    _flatController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  List<String> get _availableRooms => kFlatRooms[_flatType] ?? [];

  void _goToStep2() {
    final flat = _flatController.text.trim();
    if (flat.isEmpty) {
      setState(() => _error = 'Please enter a flat number');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
      _selectedRoom = _availableRooms.first;
    });
    _pageController.animateToPage(1,
        duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
  }

  Future<void> _finish() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter your name');
      return;
    }
    if (_selectedRoom == null) {
      setState(() => _error = 'Please select your room');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final firestoreService = ref.read(firestoreServiceProvider);
      final notificationService = ref.read(notificationServiceProvider);

      // Sign in anonymously (no-op if already signed in)
      final user = await authService.signInAnonymously();

      final flatId = _flatController.text.trim();

      // Save flat info
      await firestoreService.saveFlatInfo(
        flatId: flatId,
        type: _flatType,
      );

      // Save user profile
      final profile = UserProfile(
        uid: user.uid,
        name: name,
        flatId: flatId,
        room: _selectedRoom!,
      );
      await firestoreService.saveUserProfile(profile);

      // Register FCM
      await notificationService.initialize(uid: user.uid);

      if (mounted) context.go('/home');
    } catch (e) {
      setState(() {
        _error = 'Setup failed: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              const _OnboardingHeader(),
              const SizedBox(height: 24),

              // Progress bar
              _ProgressBar(step: _step),
              const SizedBox(height: 32),

              // Pages
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _Step1(
                      flatController: _flatController,
                      flatType: _flatType,
                      onFlatTypeChanged: (v) =>
                          setState(() => _flatType = v),
                      error: _step == 0 ? _error : null,
                      onNext: _goToStep2,
                    ),
                    _Step2(
                      nameController: _nameController,
                      rooms: _availableRooms,
                      selectedRoom: _selectedRoom,
                      onRoomChanged: (v) => setState(() => _selectedRoom = v),
                      error: _step == 1 ? _error : null,
                      loading: _loading,
                      onBack: () {
                        setState(() {
                          _step = 0;
                          _error = null;
                        });
                        _pageController.animateToPage(0,
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeInOut);
                      },
                      onFinish: _finish,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.primary, AppTheme.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.ac_unit_rounded,
              color: Colors.white, size: 28),
        ),
        const SizedBox(height: 16),
        const Text(
          'AC Sync',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Coordinate AC with your flatmates',
          style: TextStyle(
            fontSize: 15,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final int step;

  const _ProgressBar({required this.step});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step ${step + 1} of 2',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (step + 1) / 2,
            backgroundColor: AppTheme.border,
            color: AppTheme.primary,
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Step 1: Flat info
// ---------------------------------------------------------------------------
class _Step1 extends StatelessWidget {
  final TextEditingController flatController;
  final String flatType;
  final ValueChanged<String> onFlatTypeChanged;
  final String? error;
  final VoidCallback onNext;

  const _Step1({
    required this.flatController,
    required this.flatType,
    required this.onFlatTypeChanged,
    required this.error,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your Flat',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Enter your flat details to get started.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 28),

        // Flat number
        const Text(
          'Flat Number',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: flatController,
          keyboardType: TextInputType.text,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            hintText: 'e.g. A-101 or 304',
            prefixIcon:
                Icon(Icons.home_outlined, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(height: 20),

        // Flat type
        const Text(
          'Flat Type',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 10),
        Row(
          children: kFlatTypes.map((type) {
            final selected = flatType == type;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                    right: type == kFlatTypes.last ? 0 : 10),
                child: _TypeChip(
                  label: type,
                  selected: selected,
                  onTap: () => onFlatTypeChanged(type),
                ),
              ),
            );
          }).toList(),
        ),

        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!,
              style:
                  const TextStyle(color: AppTheme.danger, fontSize: 13)),
        ],

        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onNext,
            child: const Text('Continue'),
          ),
        ),
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TypeChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2: User info
// ---------------------------------------------------------------------------
class _Step2 extends StatelessWidget {
  final TextEditingController nameController;
  final List<String> rooms;
  final String? selectedRoom;
  final ValueChanged<String?> onRoomChanged;
  final String? error;
  final bool loading;
  final VoidCallback onBack;
  final VoidCallback onFinish;

  const _Step2({
    required this.nameController,
    required this.rooms,
    required this.selectedRoom,
    required this.onRoomChanged,
    required this.error,
    required this.loading,
    required this.onBack,
    required this.onFinish,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'About You',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Let your flatmates know who you are.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 28),

        // Name
        const Text(
          'Your Name',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: nameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'e.g. Priya',
            prefixIcon:
                Icon(Icons.person_outline, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(height: 20),

        // Room selection
        const Text(
          'Your Room',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 10),
        Row(
          children: rooms.map((room) {
            final selected = selectedRoom == room;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                    right: room == rooms.last ? 0 : 10),
                child: _TypeChip(
                  label: room,
                  selected: selected,
                  onTap: () => onRoomChanged(room),
                ),
              ),
            );
          }).toList(),
        ),

        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!,
              style:
                  const TextStyle(color: AppTheme.danger, fontSize: 13)),
        ],

        const Spacer(),

        // Buttons row
        Row(
          children: [
            OutlinedButton(
              onPressed: onBack,
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              ),
              child: const Text('Back'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: loading ? null : onFinish,
                child: loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Get Started'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
