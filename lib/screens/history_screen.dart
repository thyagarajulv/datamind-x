import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../models/qr_transaction.dart';
import '../models/upi_profile.dart';
import '../providers/app_state_provider.dart';
import 'active_qr_screen.dart';

enum _HistoryFilter { all, paid, expired }

/// Local transaction history screen with daily summary, status filters, and QR regeneration.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;

  List<QrTransaction> _applyFilter(List<QrTransaction> all) {
    switch (_filter) {
      case _HistoryFilter.all:
        return all;
      case _HistoryFilter.paid:
        return all.where((t) => t.status == TransactionStatus.paid).toList();
      case _HistoryFilter.expired:
        return all.where((t) => t.status == TransactionStatus.expired).toList();
    }
  }

  UpiProfile _resolveProfileForTransaction(
    AppStateProvider appState,
    QrTransaction tx,
  ) {
    for (final profile in appState.profiles) {
      if (profile.id == tx.profileId) return profile;
    }
    return appState.activeProfile ??
        UpiProfile(
          id: tx.profileId,
          vpa: tx.vpa,
          displayName: tx.profileName,
          defaultDurationSeconds: tx.durationSeconds,
          createdAt: tx.createdAt,
        );
  }

  Future<void> _onTransactionTap(
    BuildContext context,
    AppStateProvider appState,
    QrTransaction tx,
  ) async {
    final shouldRegenerate = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final formattedAmount = CurrencyFormatter.formatInr(tx.amount);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  formattedAmount,
                  style: Theme.of(sheetCtx).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${tx.profileName} (${tx.vpa})',
                  style: Theme.of(sheetCtx).textTheme.bodyMedium,
                ),
                if (tx.note.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text('Note: ${tx.note}'),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('history_regenerate_qr_button'),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Regenerate QR'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (shouldRegenerate == true && context.mounted) {
      final profile = _resolveProfileForTransaction(appState, tx);
      await Navigator.of(context).push(
        MaterialPageRoute<bool>(
          builder: (_) => ActiveQrScreen(
            profile: profile,
            amount: tx.amount,
            note: tx.note,
            duration: Duration(
              seconds: tx.durationSeconds > 0 ? tx.durationSeconds : 120,
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = _applyFilter(appState.transactions);
    final todayTotal = CurrencyFormatter.formatInr(appState.todayTotalCollected);
    final todayCount = appState.todayPaidCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction History'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[
                    AppTheme.navyPrimary,
                    AppTheme.navySecondary,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    "Today's Total Collected",
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    todayTotal,
                    key: const Key('today_total_collected'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$todayCount ${todayCount == 1 ? 'payment' : 'payments'} received today',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                FilterChip(
                  label: const Text('All'),
                  selected: _filter == _HistoryFilter.all,
                  onSelected: (_) => setState(() => _filter = _HistoryFilter.all),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Paid'),
                  selected: _filter == _HistoryFilter.paid,
                  onSelected: (_) => setState(() => _filter = _HistoryFilter.paid),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Expired'),
                  selected: _filter == _HistoryFilter.expired,
                  onSelected: (_) =>
                      setState(() => _filter = _HistoryFilter.expired),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 52,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No transactions yet',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Generated QR codes marked Paid or Expired will appear here.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final tx = filtered[index];
                      final isPaid = tx.status == TransactionStatus.paid;
                      final badgeColor = isPaid
                          ? AppTheme.paidEmerald
                          : AppTheme.warningAmber;

                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          onTap: () => _onTransactionTap(context, appState, tx),
                          title: Row(
                            children: <Widget>[
                              Text(
                                CurrencyFormatter.formatInr(tx.amount),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isPaid ? 'Paid' : 'Expired',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: badgeColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                if (tx.note.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Text(
                                      tx.note,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                Text(
                                  '${tx.profileName} • ${CurrencyFormatter.formatDateTime(tx.completedAt)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
