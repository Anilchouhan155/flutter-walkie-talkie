import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

/// Manages all audio playback in AC Sync.
///
/// Sound files must be placed in assets/sounds/:
///   - ac_on.mp3     → played when any AC is turned on
///   - ac_off.mp3    → played when any AC is turned off
///   - ting_ting.mp3 → played when a walkie-talkie ping arrives
///
/// Preferences are read from SharedPreferences before playing.
class SoundService {
  final AudioPlayer _player = AudioPlayer();

  /// Plays the AC-on sound if the user preference is enabled.
  Future<void> playAcOn() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(kPrefSoundAcOn) ?? true;
    if (!enabled) return;
    await _play(kSoundAcOn);
  }

  /// Plays the AC-off sound if the user preference is enabled.
  Future<void> playAcOff() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(kPrefSoundAcOff) ?? true;
    if (!enabled) return;
    await _play(kSoundAcOff);
  }

  /// Plays the ting-ting notification sound (always plays, no pref gate).
  Future<void> playTingTing() async {
    await _play(kSoundTingTing);
  }

  Future<void> _play(String filename) async {
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$filename'));
    } catch (e) {
      // Sound file may not exist during development – fail gracefully.
      debugPrint('[SoundService] Could not play $filename: $e');
    }
  }

  /// Release the audio player when done.
  void dispose() {
    _player.dispose();
  }
}
