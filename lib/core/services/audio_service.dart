import 'package:flutter/services.dart';

class LudoAudio {
  /// Play haptic & audio feedback for dice rolling
  static void diceRoll() {
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
  }

  /// Play haptic & audio feedback for pawn stepping
  static void pawnStep() {
    HapticFeedback.lightImpact();
    SystemSound.play(SystemSoundType.click);
  }

  /// Play dramatic haptic & audio feedback for pawn capture clash
  static void pawnCapture() {
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
  }

  /// Play celebratory haptic & audio feedback for game win
  static void winFanfare() {
    HapticFeedback.vibrate();
    SystemSound.play(SystemSoundType.alert);
  }
}
