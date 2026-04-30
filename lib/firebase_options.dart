// ============================================================================
// PLACEHOLDER - You must run `flutterfire configure` to generate this file.
// ============================================================================
//
// This file contains your Firebase project configuration. It is generated
// automatically by the FlutterFire CLI. Do NOT commit real keys to source
// control.
//
// SETUP INSTRUCTIONS:
// -------------------
// 1. Install the FlutterFire CLI:
//      dart pub global activate flutterfire_cli
//
// 2. Make sure you are logged in to Firebase:
//      firebase login
//
// 3. From the project root, run:
//      flutterfire configure
//
//    Select your existing Firebase project (the same one the web app uses).
//    Select the platforms: Android, iOS (add others as needed).
//
// 4. This file will be overwritten with your real configuration.
//
// IMPORTANT: The Flutter app must use the SAME Firebase project as the web app
// so both apps share Firestore data in real time.
//
// After running flutterfire configure, delete this comment block and keep
// only the generated DefaultFirebaseOptions class.
// ============================================================================

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    // ignore: dead_code
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // =========================================================================
  // REPLACE THE VALUES BELOW with your real Firebase config after running
  // `flutterfire configure`. The values shown here are placeholders only.
  // =========================================================================

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'YOUR_ANDROID_API_KEY',
    appId: 'YOUR_ANDROID_APP_ID',
    messagingSenderId: 'YOUR_MESSAGING_SENDER_ID',
    projectId: 'YOUR_PROJECT_ID',
    storageBucket: 'YOUR_PROJECT_ID.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'YOUR_IOS_API_KEY',
    appId: 'YOUR_IOS_APP_ID',
    messagingSenderId: 'YOUR_MESSAGING_SENDER_ID',
    projectId: 'YOUR_PROJECT_ID',
    storageBucket: 'YOUR_PROJECT_ID.appspot.com',
    iosBundleId: 'com.example.acSync',
  );
}
