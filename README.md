# AC Sync — Flutter App

Real-time AC coordination app for flatmates. Mobile companion to the existing React PWA.  
Both apps share the **same Firebase project and Firestore data** — changes on mobile reflect instantly on web, and vice versa.

---

## Features

- **Onboarding** — Enter flat number, flat type, name, and your room
- **Home Screen** — Live room cards with AC on/off, active-since timer, who turned it on
- **Room control** — You can only toggle your own room; other rooms show "Not Your Room"
- **Coordination request** — Banner appears when a flatmate turns on AC while yours is on
- **High-load warning** — 5-min countdown when 2+ ACs run simultaneously
- **Walkie-Talkie** — WebRTC push-to-talk with Live/Away status and peer list
- **Annoy button** — Random funny ping when all peers are Away
- **Activity log** — Last 10 on/off events with IST timestamps
- **Settings** — Sound toggles, push notification toggle, reset/re-onboard
- **Push Notifications** — FCM for foreground + background AC status changes

---

## Tech Stack

| Concern | Package |
|---|---|
| State management | `flutter_riverpod` |
| Navigation | `go_router` |
| Firebase | `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging` |
| WebRTC | `flutter_webrtc` |
| Socket.io | `socket_io_client` |
| Audio | `audioplayers` |
| Storage | `shared_preferences` |
| Time formatting | `intl` |

---

## Setup Instructions

### 1. Prerequisites

```bash
# Flutter SDK >= 3.2.0
flutter --version

# Firebase CLI
npm install -g firebase-tools
firebase login

# FlutterFire CLI
dart pub global activate flutterfire_cli
```

### 2. Clone / Create the project

If starting fresh alongside this source:

```bash
# The source is already in ac-sync-flutter/
# Just get dependencies:
cd ac-sync-flutter
flutter pub get
```

### 3. Connect to Firebase (REQUIRED)

> You must connect to the **same Firebase project** that your web app uses.

```bash
# From inside the ac-sync-flutter directory:
flutterfire configure
```

- Select your existing Firebase project from the list
- Select platforms: **android** and **ios**
- This overwrites `lib/firebase_options.dart` with your real config

> **Never commit** `google-services.json` or `GoogleService-Info.plist` to a public repo.

### 4. Android setup

1. `flutterfire configure` places `android/app/google-services.json` automatically.
2. Ensure your `android/app/build.gradle` has:
   ```groovy
   apply plugin: 'com.google.gms.google-services'
   ```
3. Set minimum SDK to 21 in `android/app/build.gradle`:
   ```groovy
   minSdkVersion 21
   ```
4. For FCM on Android, no extra setup is needed — it works out of the box.

### 5. iOS setup

1. `flutterfire configure` places `ios/Runner/GoogleService-Info.plist` automatically.
2. Open `ios/Runner.xcworkspace` in Xcode.
3. Enable **Push Notifications** capability:
   - Select the Runner target → Signing & Capabilities → + Capability → Push Notifications
4. Enable **Background Modes** capability:
   - Add: Background fetch, Remote notifications
5. Set a valid Bundle ID and Team in Xcode.
6. For WebRTC mic access, `ios/Runner/Info.plist` must contain:
   ```xml
   <key>NSMicrophoneUsageDescription</key>
   <string>AC Sync needs mic access for walkie-talkie</string>
   ```

### 6. Add sound files

Place these MP3 files in `assets/sounds/`:

| File | Plays when |
|---|---|
| `ac_on.mp3` | Any AC is turned on |
| `ac_off.mp3` | Any AC is turned off |
| `ting_ting.mp3` | A walkie-talkie ping arrives |

Without these files the app runs fine (errors are caught silently), but no sounds will play.  
Free sound effects: [freesound.org](https://freesound.org), [zapsplat.com](https://www.zapsplat.com)

### 7. Configure the Walkie-Talkie signaling server

The walkie-talkie requires a WebRTC signaling server (Socket.IO).

**Option A — dart-define at build time (recommended for production)**:
```bash
flutter run --dart-define=WALKIE_SIGNALING_URL=https://your-signaling-server.com
```

**Option B — Edit `lib/constants.dart`**:
```dart
const String kWalkieSignalingUrl = 'https://your-signaling-server.com';
```

The signaling server must implement these Socket.IO events:
- `join` → joins a room (`{ room, uid, name }`)
- `room-peers` → list of existing peer UIDs in the room
- `peer-joined` / `peer-left` → broadcast when a peer joins/leaves
- `offer` / `answer` / `ice-candidate` → relay WebRTC signaling

---

## Running the App

```bash
# iOS simulator
flutter run -d "iPhone 15"

# Android emulator (must be running)
flutter run -d emulator-5554

# Specific device
flutter devices         # list connected devices
flutter run -d <device-id>

# Release build
flutter build apk --release                     # Android APK
flutter build appbundle --release               # Android App Bundle
flutter build ipa --release                     # iOS (requires Xcode)
```

---

## Firestore Security Rules

Your Firebase project should have rules that allow authenticated users to read/write their flat's data. Example:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // Users can read/write their own profile
    match /users/{uid} {
      allow read, write: if request.auth.uid == uid;
    }

    // Any authenticated user can read/write their flat
    match /flats/{flatId} {
      allow read, write: if request.auth != null;

      match /rooms/{roomName} {
        allow read, write: if request.auth != null;
      }
      match /logs/{logId} {
        allow read, write: if request.auth != null;
      }
      match /requests/{reqId} {
        allow read, write: if request.auth != null;
      }
      match /walkie/{doc} {
        allow read, write: if request.auth != null;
      }
    }
  }
}
```

---

## Push Notifications (FCM)

To send notifications when a flatmate changes AC status, you need a Cloud Function or backend that:

1. Listens to `/flats/{flatId}/rooms/{roomName}` Firestore writes
2. Reads all `/users` documents with the same `flatId`
3. Sends FCM messages to their `fcmToken` fields

Example Cloud Function (Node.js):

```javascript
exports.notifyAcChange = functions.firestore
  .document('flats/{flatId}/rooms/{roomName}')
  .onWrite(async (change, context) => {
    const data = change.after.data();
    if (!data) return;

    // Get all users in this flat
    const users = await admin.firestore()
      .collection('users')
      .where('flatId', '==', context.params.flatId)
      .get();

    const tokens = users.docs
      .map(d => d.data().fcmToken)
      .filter(Boolean);

    if (tokens.length === 0) return;

    const status = data.status === 'on' ? 'turned on' : 'turned off';
    await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title: 'AC Sync',
        body: `${data.updatedByName} ${status} AC in ${context.params.roomName}`,
      },
    });
  });
```

---

## Project Structure

```
lib/
├── main.dart                    # App entry, Firebase init, router
├── firebase_options.dart        # Generated by flutterfire configure
├── constants.dart               # Signaling URL, sound paths, annoy texts
├── models/
│   ├── user_profile.dart        # /users/{uid} model
│   ├── room_state.dart          # /flats/{id}/rooms/{name} model
│   ├── activity_log.dart        # /flats/{id}/logs/{id} model
│   └── coord_request.dart       # /flats/{id}/requests/{id} model
├── services/
│   ├── auth_service.dart        # Anonymous Firebase Auth
│   ├── firestore_service.dart   # All Firestore CRUD
│   ├── sound_service.dart       # audioplayers wrapper
│   ├── notification_service.dart # FCM setup and token mgmt
│   └── walkie_talkie_service.dart # WebRTC + Socket.IO mesh
├── providers/
│   └── app_providers.dart       # All Riverpod providers
├── screens/
│   ├── onboarding_screen.dart   # 2-step setup
│   ├── home_screen.dart         # Main dashboard
│   └── settings_screen.dart     # Preferences
├── widgets/
│   ├── room_card.dart           # AC room card with toggle
│   ├── live_timer.dart          # Counting-up timer widget
│   ├── activity_log_widget.dart # Last 10 activity entries
│   ├── walkie_talkie_widget.dart # PTT + peer list UI
│   ├── coord_request_banner.dart # Coordination prompt
│   └── high_load_banner.dart    # 2+ AC warning countdown
└── theme/
    └── app_theme.dart           # Material 3 theme (Indigo #4F46E5)
```

---

## Troubleshooting

| Problem | Solution |
|---|---|
| `firebase_options.dart` not found | Run `flutterfire configure` |
| FCM token not saving | Check Firestore rules allow writes to `/users/{uid}` |
| WebRTC not connecting | Verify `WALKIE_SIGNALING_URL` points to a running server |
| No sound playing | Check MP3 files are in `assets/sounds/` and listed in `pubspec.yaml` |
| iOS mic not working | Add `NSMicrophoneUsageDescription` to `ios/Runner/Info.plist` |
| Android build fails | Ensure `minSdkVersion 21` in `android/app/build.gradle` |
