import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/storage/secure_storage.dart';

class SettingsState {
  final ThemeMode themeMode;
  final bool isSoundEnabled;
  final bool isHapticsEnabled;
  final bool isAutoMoveEnabled;

  const SettingsState({
    this.themeMode         = ThemeMode.dark,
    this.isSoundEnabled    = true,
    this.isHapticsEnabled  = true,
    this.isAutoMoveEnabled = true,
  });

  SettingsState copyWith({
    ThemeMode? themeMode,
    bool? isSoundEnabled,
    bool? isHapticsEnabled,
    bool? isAutoMoveEnabled,
  }) {
    return SettingsState(
      themeMode:         themeMode         ?? this.themeMode,
      isSoundEnabled:    isSoundEnabled    ?? this.isSoundEnabled,
      isHapticsEnabled:  isHapticsEnabled  ?? this.isHapticsEnabled,
      isAutoMoveEnabled: isAutoMoveEnabled ?? this.isAutoMoveEnabled,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  static const _themeKey    = 'pref_theme_mode';
  static const _soundKey    = 'pref_sound_enabled';
  static const _hapticsKey  = 'pref_haptics_enabled';
  static const _autoMoveKey = 'pref_automove_enabled';

  SettingsNotifier() : super(const SettingsState()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final themeStr    = await SecureStorage.read(_themeKey);
    final soundStr    = await SecureStorage.read(_soundKey);
    final hapticsStr  = await SecureStorage.read(_hapticsKey);
    final autoMoveStr = await SecureStorage.read(_autoMoveKey);

    ThemeMode theme = ThemeMode.dark;
    if (themeStr == 'light') theme = ThemeMode.light;
    if (themeStr == 'system') theme = ThemeMode.system;

    state = SettingsState(
      themeMode:         theme,
      isSoundEnabled:    soundStr == null ? true : soundStr == 'true',
      isHapticsEnabled:  hapticsStr == null ? true : hapticsStr == 'true',
      isAutoMoveEnabled: autoMoveStr == null ? true : autoMoveStr == 'true',
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await SecureStorage.write(_themeKey, mode.name);
  }

  Future<void> toggleSound(bool enabled) async {
    state = state.copyWith(isSoundEnabled: enabled);
    await SecureStorage.write(_soundKey, enabled.toString());
  }

  Future<void> toggleHaptics(bool enabled) async {
    state = state.copyWith(isHapticsEnabled: enabled);
    await SecureStorage.write(_hapticsKey, enabled.toString());
  }

  Future<void> toggleAutoMove(bool enabled) async {
    state = state.copyWith(isAutoMoveEnabled: enabled);
    await SecureStorage.write(_autoMoveKey, enabled.toString());
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier();
});
