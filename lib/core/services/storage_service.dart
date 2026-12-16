import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/qr_transaction.dart';
import '../../models/upi_profile.dart';

/// Persistence contract for QuickPay QR local data.
abstract class StorageService {
  Future<List<UpiProfile>> loadProfiles();
  Future<void> saveProfiles(List<UpiProfile> profiles);

  Future<String?> loadActiveProfileId();
  Future<void> saveActiveProfileId(String? profileId);

  Future<List<QrTransaction>> loadTransactions();
  Future<void> saveTransactions(List<QrTransaction> transactions);

  Future<bool> loadSoundboxEnabled();
  Future<void> saveSoundboxEnabled(bool enabled);

  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
}

/// JSON-backed [StorageService] using `shared_preferences` with defensive error handling.
class SharedPreferencesStorageService implements StorageService {
  SharedPreferencesStorageService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String _profilesKey = 'quickpay_profiles_v1';
  static const String _activeProfileIdKey = 'quickpay_active_profile_id_v1';
  static const String _transactionsKey = 'quickpay_transactions_v1';
  static const String _soundboxEnabledKey = 'quickpay_soundbox_enabled_v1';
  static const String _themeModeKey = 'quickpay_theme_mode_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences?> _getPrefs() async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<UpiProfile>> loadProfiles() async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs?.getString(_profilesKey);
      if (raw == null || raw.isEmpty) return <UpiProfile>[];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(UpiProfile.fromJson)
          .toList();
    } catch (_) {
      return <UpiProfile>[];
    }
  }

  @override
  Future<void> saveProfiles(List<UpiProfile> profiles) async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return;
      final encoded = jsonEncode(profiles.map((p) => p.toJson()).toList());
      await prefs.setString(_profilesKey, encoded);
    } catch (_) {
      // Defensive no-op on storage error.
    }
  }

  @override
  Future<String?> loadActiveProfileId() async {
    try {
      final prefs = await _getPrefs();
      return prefs?.getString(_activeProfileIdKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveActiveProfileId(String? profileId) async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return;
      if (profileId == null || profileId.isEmpty) {
        await prefs.remove(_activeProfileIdKey);
      } else {
        await prefs.setString(_activeProfileIdKey, profileId);
      }
    } catch (_) {
      // Defensive no-op on storage error.
    }
  }

  @override
  Future<List<QrTransaction>> loadTransactions() async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs?.getString(_transactionsKey);
      if (raw == null || raw.isEmpty) return <QrTransaction>[];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(QrTransaction.fromJson)
          .toList();
    } catch (_) {
      return <QrTransaction>[];
    }
  }

  @override
  Future<void> saveTransactions(List<QrTransaction> transactions) async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return;
      final encoded = jsonEncode(transactions.map((t) => t.toJson()).toList());
      await prefs.setString(_transactionsKey, encoded);
    } catch (_) {
      // Defensive no-op on storage error.
    }
  }

  @override
  Future<bool> loadSoundboxEnabled() async {
    try {
      final prefs = await _getPrefs();
      return prefs?.getBool(_soundboxEnabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> saveSoundboxEnabled(bool enabled) async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return;
      await prefs.setBool(_soundboxEnabledKey, enabled);
    } catch (_) {
      // Defensive no-op on storage error.
    }
  }

  @override
  Future<ThemeMode> loadThemeMode() async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs?.getString(_themeModeKey);
      switch (raw) {
        case 'light':
          return ThemeMode.light;
        case 'dark':
          return ThemeMode.dark;
        default:
          return ThemeMode.system;
      }
    } catch (_) {
      return ThemeMode.system;
    }
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return;
      await prefs.setString(_themeModeKey, mode.name);
    } catch (_) {
      // Defensive no-op on storage error.
    }
  }
}

/// In-memory [StorageService] ideal for headless unit and widget tests.
class InMemoryStorageService implements StorageService {
  InMemoryStorageService({
    List<UpiProfile>? initialProfiles,
    String? activeProfileId,
    List<QrTransaction>? initialTransactions,
    bool soundboxEnabled = true,
    ThemeMode themeMode = ThemeMode.system,
  })  : _profiles = List<UpiProfile>.from(initialProfiles ?? const <UpiProfile>[]),
        _activeProfileId = activeProfileId,
        _transactions = List<QrTransaction>.from(
          initialTransactions ?? const <QrTransaction>[],
        ),
        _soundboxEnabled = soundboxEnabled,
        _themeMode = themeMode;

  List<UpiProfile> _profiles;
  String? _activeProfileId;
  List<QrTransaction> _transactions;
  bool _soundboxEnabled;
  ThemeMode _themeMode;

  @override
  Future<List<UpiProfile>> loadProfiles() async =>
      List<UpiProfile>.unmodifiable(_profiles);

  @override
  Future<void> saveProfiles(List<UpiProfile> profiles) async {
    _profiles = List<UpiProfile>.from(profiles);
  }

  @override
  Future<String?> loadActiveProfileId() async => _activeProfileId;

  @override
  Future<void> saveActiveProfileId(String? profileId) async {
    _activeProfileId = profileId;
  }

  @override
  Future<List<QrTransaction>> loadTransactions() async =>
      List<QrTransaction>.unmodifiable(_transactions);

  @override
  Future<void> saveTransactions(List<QrTransaction> transactions) async {
    _transactions = List<QrTransaction>.from(transactions);
  }

  @override
  Future<bool> loadSoundboxEnabled() async => _soundboxEnabled;

  @override
  Future<void> saveSoundboxEnabled(bool enabled) async {
    _soundboxEnabled = enabled;
  }

  @override
  Future<ThemeMode> loadThemeMode() async => _themeMode;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    _themeMode = mode;
  }
}
