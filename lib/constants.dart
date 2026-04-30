/// App-wide constants for AC Sync Flutter app.
library;

// ---------------------------------------------------------------------------
// Signaling server URL for Walkie-Talkie WebRTC
// ---------------------------------------------------------------------------
// Change this to your deployed signaling server URL.
// You can also override via dart-define at build time:
//   flutter run --dart-define=WALKIE_SIGNALING_URL=https://your-server.com
const String kWalkieSignalingUrl = String.fromEnvironment(
  'WALKIE_SIGNALING_URL',
  defaultValue: 'https://your-signaling-server.com',
);

// ---------------------------------------------------------------------------
// Flat / Room configuration
// ---------------------------------------------------------------------------
const List<String> kFlatTypes = ['2 BHK', '3 BHK'];

const Map<String, List<String>> kFlatRooms = {
  '2 BHK': ['Room A', 'Room B'],
  '3 BHK': ['Room A', 'Room B', 'Room C'],
};

// ---------------------------------------------------------------------------
// Firestore collection / document paths
// ---------------------------------------------------------------------------
const String kUsersCollection = 'users';
const String kFlatsCollection = 'flats';
const String kRoomsCollection = 'rooms';
const String kLogsCollection = 'logs';
const String kRequestsCollection = 'requests';
const String kWalkieCollection = 'walkie';
const String kWalkieTalkingDoc = 'talking';
const String kWalkiePingDoc = 'ping';
const String kWalkieStatusesDoc = 'statuses';

// ---------------------------------------------------------------------------
// Sound asset paths (relative to assets/sounds/)
// ---------------------------------------------------------------------------
// Place MP3 files in assets/sounds/ with these exact names.
const String kSoundAcOn = 'ac_on.mp3';
const String kSoundAcOff = 'ac_off.mp3';
const String kSoundTingTing = 'ting_ting.mp3';

// ---------------------------------------------------------------------------
// Annoy button random texts (shown when all peers are Away)
// ---------------------------------------------------------------------------
const List<String> kAnnoyTexts = [
  'Yo, you alive in there? 👀',
  'AC emergency meeting required ASAP 🚨',
  'HELLO?? Anyone home?? 📢',
  'Your flatmate is sending SOS signals 🆘',
  'The AC is crying, come talk 😭',
  'Ping! Did you fall asleep? 💤',
  'Urgent AC coordination needed! ⚡',
  'Rise and shine, AC duty calls 🌅',
  'Your presence is requested in the living room 🏠',
  'Beep boop - human required for AC decisions 🤖',
  'Alert: Flatmate requires your attention NOW 🔔',
  'The vibes are off without you here 🌊',
];

// ---------------------------------------------------------------------------
// High-load timer settings
// ---------------------------------------------------------------------------
/// How many ACs must be on to trigger the high-load warning.
const int kHighLoadThreshold = 2;

/// How long (minutes) all ACs must be on before showing the countdown.
const int kHighLoadTriggerMinutes = 5;

/// Duration of the high-load countdown (minutes).
const int kHighLoadCountdownMinutes = 5;

// ---------------------------------------------------------------------------
// Coordination request settings
// ---------------------------------------------------------------------------
/// How long (minutes) a coordination request stays active.
const int kRequestExpireMinutes = 10;

// ---------------------------------------------------------------------------
// Activity log
// ---------------------------------------------------------------------------
const int kMaxLogEntries = 10;

// ---------------------------------------------------------------------------
// SharedPreferences keys
// ---------------------------------------------------------------------------
const String kPrefSoundAcOn = 'pref_sound_ac_on';
const String kPrefSoundAcOff = 'pref_sound_ac_off';
const String kPrefNotifications = 'pref_notifications';

// ---------------------------------------------------------------------------
// Design tokens (match web app)
// ---------------------------------------------------------------------------
const String kColorPrimaryHex = '#4F46E5'; // Indigo
const String kColorBgHex = '#F4F4F7';
