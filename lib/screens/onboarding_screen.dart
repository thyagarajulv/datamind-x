import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/upi_uri_builder.dart';
import '../providers/app_state_provider.dart';

/// First-launch onboarding screen to configure the initial merchant/personal UPI profile.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const List<int> durationPresetsSeconds = <int>[
    60,
    120,
    300,
    900,
    1800,
  ];

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _vpaController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  int _selectedDurationSeconds = 120;
  bool _isSaving = false;

  @override
  void dispose() {
    _vpaController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  String _presetLabel(int seconds) {
    final mins = seconds ~/ 60;
    return '$mins min';
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      final appState = AppStateScope.read(context);
      await appState.addProfile(
        vpa: _vpaController.text.trim(),
        displayName: _nameController.text.trim(),
        defaultDurationSeconds: _selectedDurationSeconds,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[
                        AppTheme.navyPrimary,
                        AppTheme.navySecondary,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.qr_code_2_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'QuickPay QR',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Accept amount-locked, time-bound UPI payments completely offline.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Set up your first UPI Profile',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your UPI ID stays strictly on this device. You can add more profiles anytime.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const Key('onboarding_vpa_field'),
                  controller: _vpaController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'UPI ID (VPA)',
                    hintText: 'e.g. myshop@okicici',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: UpiUriBuilder.validateVpa,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('onboarding_name_field'),
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Display / Shop Name',
                    hintText: 'e.g. Sharma Kirana Store',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                  validator: UpiUriBuilder.validatePayeeName,
                ),
                const SizedBox(height: 22),
                Text(
                  'Default QR Expiry Duration',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: OnboardingScreen.durationPresetsSeconds.map((secs) {
                    final selected = _selectedDurationSeconds == secs;
                    return ChoiceChip(
                      label: Text(_presetLabel(secs)),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _selectedDurationSeconds = secs);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  key: const Key('onboarding_submit_button'),
                  onPressed: _isSaving ? null : _submit,
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    _isSaving ? 'Saving...' : 'Save & Start Accepting Payments',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
