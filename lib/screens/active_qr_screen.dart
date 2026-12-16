import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/services/device_services.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/upi_uri_builder.dart';
import '../models/qr_transaction.dart';
import '../models/upi_profile.dart';
import '../providers/app_state_provider.dart';

/// Displays an amount-locked, time-bound NPCI UPI QR code with wall-clock expiry.
class ActiveQrScreen extends StatefulWidget {
  const ActiveQrScreen({
    super.key,
    required this.profile,
    required this.amount,
    this.note = '',
    required this.duration,
    this.appState,
    this.brightnessService,
    this.soundboxService,
    this.qrShareService,
    this.nowProvider,
  });

  final UpiProfile profile;
  final double amount;
  final String note;
  final Duration duration;
  final AppStateProvider? appState;
  final BrightnessService? brightnessService;
  final SoundboxService? soundboxService;
  final QrShareService? qrShareService;
  final DateTime Function()? nowProvider;

  @override
  State<ActiveQrScreen> createState() => _ActiveQrScreenState();
}

class _ActiveQrScreenState extends State<ActiveQrScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey _qrCardKey = GlobalKey();

  late final AnimationController _pulseController;
  late String _upiUri;
  late String _transactionId;
  late DateTime _createdAt;
  late DateTime _expiresAt;
  DateTime? _expiredAt;
  late Duration _remaining;
  Timer? _ticker;

  bool _isExpired = false;
  bool _hasFinalized = false;
  bool _isBusy = false;

  DateTime _now() => (widget.nowProvider ?? clock.now)();

  AppStateProvider? _resolveAppState() {
    if (widget.appState != null) return widget.appState;
    return context.getInheritedWidgetOfExactType<AppStateScope>()?.notifier;
  }

  BrightnessService _resolveBrightnessService() {
    return widget.brightnessService ??
        _resolveAppState()?.brightnessService ??
        const PlatformBrightnessService();
  }

  SoundboxService _resolveSoundboxService() {
    return widget.soundboxService ??
        _resolveAppState()?.soundboxService ??
        PlatformSoundboxService();
  }

  QrShareService _resolveQrShareService() {
    return widget.qrShareService ??
        _resolveAppState()?.qrShareService ??
        const PlatformQrShareService();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _upiUri = UpiUriBuilder.build(
      vpa: widget.profile.vpa,
      payeeName: widget.profile.displayName,
      amount: widget.amount,
      note: widget.note,
    );

    _startNewTimerSession(boostBrightness: false);
    unawaited(_boostBrightness());
  }

  void _startNewTimerSession({bool boostBrightness = true}) {
    _ticker?.cancel();
    final now = _now();
    _createdAt = now;
    _expiresAt = now.add(widget.duration);
    _expiredAt = null;
    _remaining = widget.duration;
    _isExpired = false;
    _hasFinalized = false;
    _transactionId = 'tx_${now.microsecondsSinceEpoch}';

    if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
    if (boostBrightness) {
      unawaited(_boostBrightness());
    }

    _ticker = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _syncCountdown(),
    );
  }

  Future<void> _boostBrightness() async {
    await _resolveBrightnessService().setMaxBrightness();
  }

  Future<void> _resetBrightness() async {
    await _resolveBrightnessService().resetBrightness();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isExpired && !_hasFinalized) {
      _syncCountdown();
    }
  }

  void _syncCountdown() {
    if (!mounted || _isExpired || _hasFinalized) return;
    final now = _now();
    if (now.isAfter(_expiresAt) || now.isAtSameMomentAs(_expiresAt)) {
      _handleExpired(now);
      return;
    }
    setState(() {
      _remaining = _expiresAt.difference(now);
    });
  }

  void _handleExpired(DateTime now) {
    if (_isExpired || _hasFinalized) return;
    _ticker?.cancel();
    _pulseController.stop();
    _hasFinalized = true;

    setState(() {
      _isExpired = true;
      _remaining = Duration.zero;
      _expiredAt = now;
    });

    unawaited(_resetBrightness());
    unawaited(_persistTransaction(TransactionStatus.expired, now));
  }

  Future<void> _persistTransaction(
    TransactionStatus status,
    DateTime completedAt,
  ) async {
    final appState = _resolveAppState();
    if (appState == null) return;
    final tx = QrTransaction(
      id: _transactionId,
      profileId: widget.profile.id,
      profileName: widget.profile.displayName,
      vpa: widget.profile.vpa,
      amount: double.parse(widget.amount.toStringAsFixed(2)),
      note: widget.note.trim(),
      status: status,
      durationSeconds: widget.duration.inSeconds,
      createdAt: _createdAt,
      completedAt: completedAt,
    );
    await appState.recordTransaction(tx);
  }

  Future<void> _markAsPaid() async {
    if (_isBusy || _hasFinalized || _isExpired) return;
    setState(() => _isBusy = true);
    _hasFinalized = true;
    _ticker?.cancel();
    _pulseController.stop();

    final now = _now();
    await _resetBrightness();
    await _persistTransaction(TransactionStatus.paid, now);

    final soundboxOn = _resolveAppState()?.soundboxEnabled ?? true;
    if (soundboxOn) {
      unawaited(_resolveSoundboxService().speakAmountReceived(widget.amount));
    }

    if (!mounted) return;
    final formatted = CurrencyFormatter.formatInr(widget.amount);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment of $formatted marked as Paid'),
        backgroundColor: AppTheme.paidEmerald,
        duration: const Duration(seconds: 2),
      ),
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _shareQr() async {
    if (_isExpired) return;
    final ok = await _resolveQrShareService().shareQrWidget(
      repaintBoundaryKey: _qrCardKey,
      amount: widget.amount,
      payeeName: widget.profile.displayName,
      note: widget.note,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to share QR on this device.'),
        ),
      );
    }
  }

  void _regenerateSameQr() {
    setState(() {
      _startNewTimerSession(boostBrightness: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _pulseController.dispose();
    unawaited(_resetBrightness());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formattedAmount = CurrencyFormatter.formatInr(widget.amount);
    final totalMs = widget.duration.inMilliseconds.clamp(1, 1 << 30);
    final progress = (_remaining.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final isWarning = !_isExpired && _remaining.inSeconds < 15;
    final countdownText = CurrencyFormatter.formatCountdown(_remaining);
    final accentColor = isWarning
        ? AppTheme.warningCoral
        : (_isExpired ? AppTheme.warningAmber : colorScheme.primary);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        unawaited(_resetBrightness());
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Active Payment QR'),
          actions: <Widget>[
            if (!_isExpired)
              IconButton(
                key: const Key('share_qr_button'),
                tooltip: 'Share QR',
                onPressed: _shareQr,
                icon: const Icon(Icons.share_outlined),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (!_isExpired) ...<Widget>[
                  _buildLiveStatusBar(
                    theme: theme,
                    accentColor: accentColor,
                    countdownText: countdownText,
                    progress: progress,
                    isWarning: isWarning,
                  ),
                  const SizedBox(height: 16),
                  RepaintBoundary(
                    key: _qrCardKey,
                    child: _buildQrCard(theme, formattedAmount),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const Key('mark_paid_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.paidEmerald,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isBusy ? null : _markAsPaid,
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text('Mark as Paid ($formattedAmount)'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('share_qr_secondary_button'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _shareQr,
                    icon: const Icon(Icons.ios_share_rounded),
                    label: const Text('Share QR Card'),
                  ),
                ] else ...<Widget>[
                  _buildExpiredCard(theme, formattedAmount),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiveStatusBar({
    required ThemeData theme,
    required Color accentColor,
    required String countdownText,
    required double progress,
    required bool isWarning,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final opacity = 0.45 + (0.55 * _pulseController.value);
                    return Opacity(opacity: opacity, child: child);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isWarning
                          ? AppTheme.warningCoral.withValues(alpha: 0.14)
                          : AppTheme.paidEmerald.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isWarning
                                ? AppTheme.warningCoral
                                : AppTheme.paidEmerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'LIVE',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: isWarning
                                ? AppTheme.warningCoral
                                : AppTheme.paidEmerald,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Icon(Icons.timer_outlined, size: 18, color: accentColor),
                const SizedBox(width: 6),
                Text(
                  '$countdownText remaining',
                  key: const Key('countdown_text'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: accentColor.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Pure #FFFFFF card with #000000 QR modules even in Dark Mode for reliable camera scanning.
  Widget _buildQrCard(ThemeData theme, String formattedAmount) {
    final trimmedNote = widget.note.trim();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Text(
            widget.profile.displayName,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: const Color(0xFF0F172A),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.profile.vpa,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: const Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            formattedAmount,
            key: const Key('active_qr_amount'),
            style: theme.textTheme.headlineMedium?.copyWith(
              color: const Color(0xFF0F2744),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFFFFFFF),
            child: QrImageView(
              data: _upiUri,
              version: QrVersions.auto,
              size: 220,
              backgroundColor: const Color(0xFFFFFFFF),
              errorCorrectionLevel: QrErrorCorrectLevel.M,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Color(0xFF000000),
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(0xFF000000),
              ),
            ),
          ),
          if (trimmedNote.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                trimmedNote,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF334155),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Scan with any UPI app (GPay, PhonePe, Paytm, BHIM)',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpiredCard(ThemeData theme, String formattedAmount) {
    final expiredTimestamp =
        CurrencyFormatter.formatTimeOnly(_expiredAt ?? _expiresAt);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.warningAmber.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.timer_off_outlined,
                size: 48,
                color: AppTheme.warningAmber,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'QR Expired',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This payment request for $formattedAmount expired at $expiredTimestamp and can no longer be scanned.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            if (widget.note.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Chip(label: Text(widget.note.trim())),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('regenerate_qr_button'),
              onPressed: _regenerateSameQr,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Regenerate Same QR'),
            ),
          ],
        ),
      ),
    );
  }
}
