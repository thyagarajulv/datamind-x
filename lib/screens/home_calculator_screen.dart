import 'package:flutter/material.dart';

import '../core/utils/currency_formatter.dart';
import '../core/utils/expression_evaluator.dart';
import '../core/utils/upi_uri_builder.dart';
import '../models/upi_profile.dart';
import '../providers/app_state_provider.dart';
import 'active_qr_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

/// Home screen featuring profile switcher, arithmetic mini-calculator, and timer presets.
class HomeCalculatorScreen extends StatefulWidget {
  const HomeCalculatorScreen({super.key});

  static const List<int> quickDurationsSeconds = <int>[60, 120, 300, 900];

  @override
  State<HomeCalculatorScreen> createState() => _HomeCalculatorScreenState();
}

class _HomeCalculatorScreenState extends State<HomeCalculatorScreen> {
  final TextEditingController _noteController = TextEditingController();

  String _expression = '';
  int _selectedDurationSeconds = 120;
  String? _lastSyncedProfileId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = AppStateScope.of(context).activeProfile;
    if (active != null && active.id != _lastSyncedProfileId) {
      _lastSyncedProfileId = active.id;
      _selectedDurationSeconds = active.defaultDurationSeconds;
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    setState(() {
      _expression = ExpressionEvaluator.appendDigit(_expression, digit);
    });
  }

  void _onDecimal() {
    setState(() {
      _expression = ExpressionEvaluator.appendDecimal(_expression);
    });
  }

  void _onOperator(String op) {
    setState(() {
      _expression = ExpressionEvaluator.appendOperator(_expression, op);
    });
  }

  void _onBackspace() {
    setState(() {
      _expression = ExpressionEvaluator.backspace(_expression);
    });
  }

  void _onClear() {
    setState(() {
      _expression = '';
    });
  }

  Future<void> _showCustomDurationDialog() async {
    final controller = TextEditingController(
      text: (_selectedDurationSeconds ~/ 60).clamp(1, 60).toString(),
    );
    final minutes = await showDialog<int>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Custom QR Duration'),
          content: TextField(
            key: const Key('custom_duration_input'),
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Minutes (1 - 60)',
              hintText: 'e.g. 10',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                if (parsed != null && parsed >= 1 && parsed <= 60) {
                  Navigator.of(ctx).pop(parsed);
                }
              },
              child: const Text('Apply'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    if (minutes != null && mounted) {
      setState(() {
        _selectedDurationSeconds = minutes * 60;
      });
    }
  }

  void _showProfileSwitcherSheet() {
    final appState = AppStateScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final activeId = appState.activeProfile?.id;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Switch UPI Profile',
                      style: Theme.of(sheetContext)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        SettingsScreen.showProfileEditorDialog(context);
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('New Profile'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...appState.profiles.map((profile) {
                  final selected = profile.id == activeId;
                  return ListTile(
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: selected
                          ? Theme.of(sheetContext).colorScheme.primary
                          : null,
                    ),
                    title: Text(
                      profile.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(profile.vpa),
                    onTap: () async {
                      await appState.setActiveProfile(profile.id);
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _generateTimedQr(UpiProfile profile, double amount) async {
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ActiveQrScreen(
          profile: profile,
          amount: amount,
          note: _noteController.text.trim(),
          duration: Duration(seconds: _selectedDurationSeconds),
        ),
      ),
    );
    if (paid == true && mounted) {
      setState(() {
        _expression = '';
        _noteController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final profile = appState.activeProfile;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (profile == null) {
      return const SizedBox.shrink();
    }

    final evalResult = ExpressionEvaluator.evaluate(_expression);
    final rawAmount = evalResult.valueOrZero;
    final roundedAmount = double.parse(rawAmount.toStringAsFixed(2));
    final amountError = _expression.isEmpty || evalResult.hasError
        ? null
        : (roundedAmount > UpiUriBuilder.maxAmount
            ? 'Max UPI limit is ₹1,00,000.00'
            : null);
    final canGenerate = !evalResult.hasError &&
        roundedAmount > 0 &&
        roundedAmount <= UpiUriBuilder.maxAmount;

    final isPresetDuration = HomeCalculatorScreen.quickDurationsSeconds
        .contains(_selectedDurationSeconds);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: InkWell(
          key: const Key('profile_switcher_pill'),
          borderRadius: BorderRadius.circular(24),
          onTap: _showProfileSwitcherSheet,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.storefront_rounded,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    profile.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('history_button'),
            tooltip: 'History',
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HistoryScreen(),
                ),
              );
            },
          ),
          IconButton(
            key: const Key('settings_button'),
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 20).clamp(0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Display Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    _expression.isEmpty
                                        ? 'Enter amount or expression'
                                        : _expression,
                                    key: const Key('expression_display'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: const Key('calc_backspace'),
                                  tooltip: 'Backspace',
                                  visualDensity: VisualDensity.compact,
                                  onPressed:
                                      _expression.isEmpty ? null : _onBackspace,
                                  icon: const Icon(Icons.backspace_outlined),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              CurrencyFormatter.formatInr(roundedAmount),
                              key: const Key('evaluated_amount_display'),
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: (evalResult.hasError || amountError != null)
                                    ? colorScheme.error
                                    : colorScheme.onSurface,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (evalResult.hasError || amountError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  evalResult.errorMessage ?? amountError!,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Optional Note Field
                    TextField(
                      key: const Key('note_input'),
                      controller: _noteController,
                      maxLength: UpiUriBuilder.maxNoteLength,
                      maxLines: 1,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Note / Bill Ref (optional)',
                        hintText: 'e.g. Table 4 / Order #12',
                        prefixIcon: Icon(Icons.edit_note_rounded),
                        counterText: '',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Timer Duration Selector
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.timer_outlined,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          ...HomeCalculatorScreen.quickDurationsSeconds.map(
                            (secs) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text('${secs ~/ 60}m'),
                                selected: _selectedDurationSeconds == secs,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) {
                                  setState(
                                    () => _selectedDurationSeconds = secs,
                                  );
                                },
                              ),
                            ),
                          ),
                          ChoiceChip(
                            key: const Key('custom_duration_chip'),
                            label: Text(
                              isPresetDuration
                                  ? 'Custom'
                                  : '${_selectedDurationSeconds ~/ 60}m',
                            ),
                            selected: !isPresetDuration,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => _showCustomDurationDialog(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Tactile Keypad
                    _buildKeypad(theme, colorScheme),
                    const SizedBox(height: 12),

                    // Primary CTA
                    FilledButton.icon(
                      key: const Key('generate_qr_button'),
                      onPressed: canGenerate
                          ? () => _generateTimedQr(profile, roundedAmount)
                          : null,
                      icon: const Icon(Icons.qr_code_2_rounded),
                      label: const Text('Generate Timed QR'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildKeypad(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      children: <Widget>[
        _buildKeypadRow(
          <_KeySpec>[
            _KeySpec('7', onTap: () => _onDigit('7')),
            _KeySpec('8', onTap: () => _onDigit('8')),
            _KeySpec('9', onTap: () => _onDigit('9')),
            _KeySpec('÷', isOperator: true, onTap: () => _onOperator('÷')),
          ],
          theme,
          colorScheme,
        ),
        const SizedBox(height: 8),
        _buildKeypadRow(
          <_KeySpec>[
            _KeySpec('4', onTap: () => _onDigit('4')),
            _KeySpec('5', onTap: () => _onDigit('5')),
            _KeySpec('6', onTap: () => _onDigit('6')),
            _KeySpec('×', isOperator: true, onTap: () => _onOperator('×')),
          ],
          theme,
          colorScheme,
        ),
        const SizedBox(height: 8),
        _buildKeypadRow(
          <_KeySpec>[
            _KeySpec('1', onTap: () => _onDigit('1')),
            _KeySpec('2', onTap: () => _onDigit('2')),
            _KeySpec('3', onTap: () => _onDigit('3')),
            _KeySpec('-', isOperator: true, onTap: () => _onOperator('-')),
          ],
          theme,
          colorScheme,
        ),
        const SizedBox(height: 8),
        _buildKeypadRow(
          <_KeySpec>[
            _KeySpec('C', isClear: true, onTap: _onClear),
            _KeySpec('0', onTap: () => _onDigit('0')),
            _KeySpec('.', onTap: _onDecimal),
            _KeySpec('+', isOperator: true, onTap: () => _onOperator('+')),
          ],
          theme,
          colorScheme,
        ),
      ],
    );
  }

  Widget _buildKeypadRow(
    List<_KeySpec> keys,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return Row(
      children: keys.asMap().entries.map((entry) {
        final index = entry.key;
        final spec = entry.value;

        final Color bgColor;
        final Color fgColor;
        if (spec.isClear) {
          bgColor = colorScheme.error.withValues(alpha: 0.12);
          fgColor = colorScheme.error;
        } else if (spec.isOperator) {
          bgColor = colorScheme.primary.withValues(alpha: 0.12);
          fgColor = colorScheme.primary;
        } else {
          bgColor = theme.cardTheme.color ?? colorScheme.surfaceContainerLowest;
          fgColor = colorScheme.onSurface;
        }

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < keys.length - 1 ? 8 : 0),
            child: Material(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: spec.onTap,
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    spec.label,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: fgColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _KeySpec {
  const _KeySpec(
    this.label, {
    required this.onTap,
    this.isOperator = false,
    this.isClear = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isOperator;
  final bool isClear;
}
