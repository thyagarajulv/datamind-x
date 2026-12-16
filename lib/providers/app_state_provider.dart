import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../core/services/device_services.dart';
import '../core/services/storage_service.dart';
import '../models/qr_transaction.dart';
import '../models/upi_profile.dart';

/// Central application state managing UPI profiles, preferences, and local history.
class AppStateProvider extends ChangeNotifier {
  AppStateProvider({
    StorageService? storage,
    BrightnessService? brightnessService,
    SoundboxService? soundboxService,
    QrShareService? qrShareService,
  })  : _storage = storage ?? SharedPreferencesStorageService(),
        brightnessService =
            brightnessService ?? const PlatformBrightnessService(),
        soundboxService = soundboxService ?? PlatformSoundboxService(),
        qrShareService = qrShareService ?? const PlatformQrShareService();

  final StorageService _storage;
  final BrightnessService brightnessService;
  final SoundboxService soundboxService;
  final QrShareService qrShareService;

  bool _isLoading = true;
  List<UpiProfile> _profiles = <UpiProfile>[];
  String? _activeProfileId;
  List<QrTransaction> _transactions = <QrTransaction>[];
  bool _soundboxEnabled = true;
  ThemeMode _themeMode = ThemeMode.system;

  bool get isLoading => _isLoading;
  List<UpiProfile> get profiles => List<UpiProfile>.unmodifiable(_profiles);
  List<QrTransaction> get transactions =>
      List<QrTransaction>.unmodifiable(_transactions);
  bool get soundboxEnabled => _soundboxEnabled;
  ThemeMode get themeMode => _themeMode;
  bool get hasProfiles => _profiles.isNotEmpty;

  UpiProfile? get activeProfile {
    if (_profiles.isEmpty) return null;
    if (_activeProfileId != null) {
      for (final profile in _profiles) {
        if (profile.id == _activeProfileId) return profile;
      }
    }
    return _profiles.first;
  }

  /// Sum of `paid` transactions completed on the current calendar date.
  double get todayTotalCollected {
    final now = clock.now();
    var sum = 0.0;
    for (final tx in _transactions) {
      if (tx.status == TransactionStatus.paid &&
          _isSameCalendarDate(tx.completedAt, now)) {
        sum += tx.amount;
      }
    }
    return double.parse(sum.toStringAsFixed(2));
  }

  /// Count of `paid` transactions completed on the current calendar date.
  int get todayPaidCount {
    final now = clock.now();
    return _transactions
        .where(
          (tx) =>
              tx.status == TransactionStatus.paid &&
              _isSameCalendarDate(tx.completedAt, now),
        )
        .length;
  }

  static bool _isSameCalendarDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Hydrates profiles, transactions, and settings from local storage.
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    final profiles = await _storage.loadProfiles();
    final activeId = await _storage.loadActiveProfileId();
    final transactions = await _storage.loadTransactions();
    final soundbox = await _storage.loadSoundboxEnabled();
    final themeMode = await _storage.loadThemeMode();

    _profiles = List<UpiProfile>.from(profiles);
    _activeProfileId = activeId;
    if (_profiles.isNotEmpty &&
        (_activeProfileId == null ||
            !_profiles.any((p) => p.id == _activeProfileId))) {
      _activeProfileId = _profiles.first.id;
    }

    _transactions = List<QrTransaction>.from(transactions)
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    _soundboxEnabled = soundbox;
    _themeMode = themeMode;
    _isLoading = false;
    notifyListeners();
  }

  Future<UpiProfile> addProfile({
    required String vpa,
    required String displayName,
    required int defaultDurationSeconds,
    bool setActive = true,
  }) async {
    final now = clock.now();
    final profile = UpiProfile(
      id: '${now.microsecondsSinceEpoch}_${_profiles.length}',
      vpa: vpa.trim(),
      displayName: displayName.trim(),
      defaultDurationSeconds: defaultDurationSeconds,
      createdAt: now,
    );
    _profiles = <UpiProfile>[..._profiles, profile];
    if (setActive || _activeProfileId == null) {
      _activeProfileId = profile.id;
      await _storage.saveActiveProfileId(_activeProfileId);
    }
    await _storage.saveProfiles(_profiles);
    notifyListeners();
    return profile;
  }

  Future<void> updateProfile(UpiProfile updated) async {
    final index = _profiles.indexWhere((p) => p.id == updated.id);
    if (index == -1) return;
    final next = List<UpiProfile>.from(_profiles);
    next[index] = updated.copyWith(
      vpa: updated.vpa.trim(),
      displayName: updated.displayName.trim(),
    );
    _profiles = next;
    await _storage.saveProfiles(_profiles);
    notifyListeners();
  }

  Future<void> deleteProfile(String profileId) async {
    _profiles = _profiles.where((p) => p.id != profileId).toList();
    if (_activeProfileId == profileId) {
      _activeProfileId = _profiles.isNotEmpty ? _profiles.first.id : null;
      await _storage.saveActiveProfileId(_activeProfileId);
    }
    await _storage.saveProfiles(_profiles);
    notifyListeners();
  }

  Future<void> setActiveProfile(String profileId) async {
    if (!_profiles.any((p) => p.id == profileId)) return;
    _activeProfileId = profileId;
    await _storage.saveActiveProfileId(profileId);
    notifyListeners();
  }

  Future<void> setSoundboxEnabled(bool enabled) async {
    _soundboxEnabled = enabled;
    await _storage.saveSoundboxEnabled(enabled);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _storage.saveThemeMode(mode);
    notifyListeners();
  }

  /// Inserts or updates a [QrTransaction] entry cleanly at the top of history.
  Future<void> recordTransaction(QrTransaction transaction) async {
    final filtered =
        _transactions.where((t) => t.id != transaction.id).toList();
    _transactions = <QrTransaction>[transaction, ...filtered]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }

  Future<void> clearTransactions() async {
    _transactions = <QrTransaction>[];
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }
}

/// Inherited notifier exposing [AppStateProvider] throughout the widget tree.
class AppStateScope extends InheritedNotifier<AppStateProvider> {
  const AppStateScope({
    super.key,
    required AppStateProvider state,
    required super.child,
  }) : super(notifier: state);

  /// Subscribes to [AppStateProvider] changes.
  static AppStateProvider of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context.');
    return scope!.notifier!;
  }

  /// Reads [AppStateProvider] without registering a rebuild dependency.
  static AppStateProvider read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context.');
    return scope!.notifier!;
  }
}
