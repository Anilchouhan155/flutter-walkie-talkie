import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'firebase_options.dart';
import 'providers/app_providers.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Register the background message handler (must be top-level function)
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  runApp(
    // ProviderScope is required for Riverpod
    const ProviderScope(
      child: AcSyncApp(),
    ),
  );
}

/// Root application widget.
class AcSyncApp extends ConsumerWidget {
  const AcSyncApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = _buildRouter(ref);

    return MaterialApp.router(
      title: 'AC Sync',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }

  GoRouter _buildRouter(WidgetRef ref) {
    return GoRouter(
      // Redirect logic: if not signed in or not onboarded, go to onboarding.
      redirect: (context, state) async {
        final authAsync = ref.read(authStateProvider);
        final profileAsync = ref.read(userProfileProvider);

        // Still loading auth state
        if (authAsync.isLoading || profileAsync.isLoading) return null;

        final user = authAsync.value;
        final profile = profileAsync.value;

        final isOnboarding = state.matchedLocation == '/onboarding';

        // Not signed in → onboarding
        if (user == null) {
          // Sign in silently first
          try {
            await ref.read(authServiceProvider).signInAnonymously();
          } catch (_) {}
          return isOnboarding ? null : '/onboarding';
        }

        // Signed in but not onboarded
        if (profile == null ||
            profile.name.isEmpty ||
            profile.flatId.isEmpty) {
          return isOnboarding ? null : '/onboarding';
        }

        // Fully onboarded → go home
        if (isOnboarding) return '/home';

        return null;
      },

      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingScreen(),
        ),
        GoRoute(
          path: '/home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],

      // Error page
      errorBuilder: (context, state) => Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppTheme.danger),
              const SizedBox(height: 16),
              Text(
                'Page not found: ${state.error}',
                style: const TextStyle(color: AppTheme.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
