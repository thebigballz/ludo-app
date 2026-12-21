import 'package:flutter/services.dart';

class LudoAudio {
  /// Play haptic & audio feedback for dice rolling
  static void diceRoll({bool soundEnabled = true, bool hapticsEnabled = true}) {
    if (hapticsEnabled) HapticFeedback.mediumImpact();
    if (soundEnabled) SystemSound.play(SystemSoundType.click);
  }

  /// Play haptic & audio feedback for pawn stepping
  static void pawnStep({bool soundEnabled = true, bool hapticsEnabled = true}) {
    if (hapticsEnabled) HapticFeedback.lightImpact();
    if (soundEnabled) SystemSound.play(SystemSoundType.click);
  }

  /// Play dramatic haptic & audio feedback for pawn capture clash
  static void pawnCapture({bool soundEnabled = true, bool hapticsEnabled = true}) {
    if (hapticsEnabled) HapticFeedback.heavyImpact();
    if (soundEnabled) SystemSound.play(SystemSoundType.alert);
  }

  /// Play celebratory haptic & audio feedback for game win
  static void winFanfare({bool soundEnabled = true, bool hapticsEnabled = true}) {
    if (hapticsEnabled) HapticFeedback.vibrate();
    if (soundEnabled) SystemSound.play(SystemSoundType.alert);
  }

  /// Play haptic & audio feedback for turn timer tick (final 5s)
  static void timerTick({bool soundEnabled = true, bool hapticsEnabled = true}) {
    if (hapticsEnabled) HapticFeedback.selectionClick();
    if (soundEnabled) SystemSound.play(SystemSoundType.click);
  }
}
