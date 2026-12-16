import 'package:flutter/material.dart';

import '../core/utils/upi_uri_builder.dart';
import '../models/upi_profile.dart';
import '../providers/app_state_provider.dart';

/// Settings screen for managing Soundbox mode, theme, and UPI profiles.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const List<int> durationPresetsSeconds = <int>[
    60,
    120,
    300,
    900,
    1800,
  ];

  static Future<void> showProfileEditorDialog(
    BuildContext context, {
    UpiProfile? existing,
  }) async {
    final appState = AppStateScope.read(context);
    final formKey = GlobalKey<FormState>();
    final vpaController = TextEditingController(text: existing?.vpa ?? '');
    final nameController =
        TextEditingController(text: existing?.displayName ?? '');
    var durationSeconds = existing?.defaultDurationSeconds ?? 120;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existing == null ? 'Add UPI Profile' : 'Edit UPI Profile'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextFormField(
                        key: const Key('profile_editor_vpa'),
                        controller: vpaController,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'UPI ID (VPA)',
                          hintText: 'merchant@okicici',
                        ),
                        validator: UpiUriBuilder.validateVpa,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('profile_editor_name'),
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Display / Shop Name',
                          hintText: 'Shop Counter',
                        ),
                        validator: UpiUriBuilder.validatePayeeName,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Default QR Duration',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: durationPresetsSeconds.map((secs) {
                          return ChoiceChip(
                            label: Text('${secs ~/ 60} min'),
                            selected: durationSeconds == secs,
                            onSelected: (_) {
                              setDialogState(() => durationSeconds = secs);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  key: const Key('profile_editor_save'),
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      if (existing == null) {
        await appState.addProfile(
          vpa: vpaController.text.trim(),
          displayName: nameController.text.trim(),
          defaultDurationSeconds: durationSeconds,
        );
      } else {
        await appState.updateProfile(
          existing.copyWith(
            vpa: vpaController.text.trim(),
            displayName: nameController.text.trim(),
            defaultDurationSeconds: durationSeconds,
          ),
        );
      }
    }

    vpaController.dispose();
    nameController.dispose();
  }

  Future<void> _confirmDeleteProfile(
    BuildContext context,
    UpiProfile profile,
  ) async {
    final appState = AppStateScope.read(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete UPI Profile?'),
        content: Text(
          'Remove "${profile.displayName}" (${profile.vpa})? Past transaction logs will stay in history.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await appState.deleteProfile(profile.id);
      if (context.mounted && !appState.hasProfiles) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final appState = AppStateScope.read(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Transaction History?'),
        content: const Text(
          'All local Paid and Expired QR logs will be permanently deleted from this device.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Clear All',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await appState.clearTransactions();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaction history cleared')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final activeId = appState.activeProfile?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  key: const Key('soundbox_toggle'),
                  title: const Text('Soundbox Voice Confirmation'),
                  subtitle: const Text(
                    'Announce received amount aloud when marked paid',
                  ),
                  secondary: const Icon(Icons.volume_up_rounded),
                  value: appState.soundboxEnabled,
                  onChanged: appState.setSoundboxEnabled,
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Appearance',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const <ButtonSegment<ThemeMode>>[
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.system,
                              label: Text('System'),
                              icon: Icon(Icons.brightness_auto_outlined),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.light,
                              label: Text('Light'),
                              icon: Icon(Icons.light_mode_outlined),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.dark,
                              label: Text('Dark'),
                              icon: Icon(Icons.dark_mode_outlined),
                            ),
                          ],
                          selected: <ThemeMode>{appState.themeMode},
                          onSelectionChanged: (selection) {
                            if (selection.isNotEmpty) {
                              appState.setThemeMode(selection.first);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'UPI Profiles',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton.icon(
                key: const Key('add_profile_button'),
                onPressed: () => showProfileEditorDialog(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Profile'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (appState.profiles.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No UPI profiles saved yet.'),
              ),
            )
          else
            Card(
              child: Column(
                children: appState.profiles.map((profile) {
                  final isActive = profile.id == activeId;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isActive
                          ? colorScheme.primary
                          : colorScheme.surfaceContainerHighest,
                      foregroundColor: isActive
                          ? colorScheme.onPrimary
                          : colorScheme.onSurfaceVariant,
                      child: const Icon(Icons.account_balance_wallet_outlined),
                    ),
                    title: Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            profile.displayName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (isActive) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Active',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      '${profile.vpa} • Default ${profile.defaultDurationSeconds ~/ 60}m',
                    ),
                    onTap: () => appState.setActiveProfile(profile.id),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Edit profile',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => showProfileEditorDialog(
                            context,
                            existing: profile,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete profile',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: colorScheme.error,
                          ),
                          onPressed: () =>
                              _confirmDeleteProfile(context, profile),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 20),
          if (appState.transactions.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () => _confirmClearHistory(context),
              icon: Icon(Icons.delete_sweep_outlined, color: colorScheme.error),
              label: Text(
                'Clear Local Transaction History',
                style: TextStyle(color: colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
