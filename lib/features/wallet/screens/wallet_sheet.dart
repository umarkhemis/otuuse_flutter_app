

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/wallet_models.dart';
import '../providers/wallet_provider.dart';

/// Call this from any screen to open the wallet bottom sheet.
/// Pass [isDriver: true] on driver screens to show the Withdraw tab.
void showWalletSheet(BuildContext context, {bool isDriver = false}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => WalletSheet(isDriver: isDriver),
  );
}

class WalletSheet extends ConsumerStatefulWidget {
  const WalletSheet({super.key, this.isDriver = false});

  final bool isDriver;

  @override
  ConsumerState<WalletSheet> createState() => _WalletSheetState();
}

class _WalletSheetState extends ConsumerState<WalletSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _customAmountController = TextEditingController();
  final _topupPhoneController = TextEditingController();
  final _withdrawAmountController = TextEditingController();
  final _withdrawPhoneController = TextEditingController();
  int? _selectedAmount;

  static const _presets = [5000, 10000, 20000, 50000];

  int get _historyTabIndex => widget.isDriver ? 2 : 1;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.isDriver ? 3 : 2,
      vsync: this,
    );
    _tabController.addListener(() {
      if (_tabController.index == _historyTabIndex &&
          ref.read(walletProvider).transactions.isEmpty) {
        ref.read(walletProvider.notifier).loadTransactions();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customAmountController.dispose();
    _topupPhoneController.dispose();
    _withdrawAmountController.dispose();
    _withdrawPhoneController.dispose();
    super.dispose();
  }

  String _formatUgx(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  Future<void> _onTopUp() async {
    int? amount = _selectedAmount;
    if (amount == null) {
      final raw = int.tryParse(_customAmountController.text.trim());
      if (raw == null || raw < 1000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Minimum top-up is UGX 1,000')),
        );
        return;
      }
      amount = raw;
    }

    final message = await ref.read(walletProvider.notifier).initiateTopup(
          amount,
          phoneNumber: _topupPhoneController.text,
        );
    if (message == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 7),
      ),
    );

    // Poll balance twice after USSD PIN approval to update UI automatically.
    await Future.delayed(const Duration(seconds: 8));
    if (mounted) await ref.read(walletProvider.notifier).refreshBalance();
    await Future.delayed(const Duration(seconds: 10));
    if (mounted) {
      await ref.read(walletProvider.notifier).refreshBalance();
      await ref.read(walletProvider.notifier).loadTransactions();
    }
  }

  Future<void> _onWithdraw() async {
    final raw = int.tryParse(_withdrawAmountController.text.trim());
    if (raw == null || raw < 5000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimum withdrawal is UGX 5,000')),
      );
      return;
    }

    final message = await ref.read(walletProvider.notifier).withdraw(
          raw,
          phoneNumber: _withdrawPhoneController.text,
        );
    if (message == null || !mounted) return;

    _withdrawAmountController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withOpacity(0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Title + balance + manual refresh button
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined, size: 22),
                const SizedBox(width: 10),
                Text('Your Wallet',
                    style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                if (walletState.isLoadingBalance)
                  const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Text(
                    walletState.balanceUgx != null
                        ? 'UGX ${_formatUgx(walletState.balanceUgx!)}'
                        : '—',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  ),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 20),
                  tooltip: 'Refresh balance',
                  onPressed: () =>
                      ref.read(walletProvider.notifier).refreshBalance(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          TabBar(
            controller: _tabController,
            tabs: [
              const Tab(text: 'Top Up'),
              if (widget.isDriver) const Tab(text: 'Withdraw'),
              const Tab(text: 'History'),
            ],
          ),

          if (walletState.errorMessage != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(walletState.errorMessage!,
                  style: TextStyle(color: Colors.red.shade900)),
            ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // ── Top-Up Tab ──────────────────────────────────────────────
                ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text('Select amount',
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _presets.map((amount) {
                        final selected = _selectedAmount == amount;
                        return ChoiceChip(
                          label: Text('UGX ${_formatUgx(amount)}'),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            _selectedAmount = selected ? null : amount;
                            if (!selected) _customAmountController.clear();
                          }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Or enter amount',
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _customAmountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly
                      ],
                      decoration: const InputDecoration(
                        prefixText: 'UGX ',
                        border: OutlineInputBorder(),
                        hintText: 'e.g. 30000',
                      ),
                      onChanged: (_) => setState(() => _selectedAmount = null),
                    ),
                    const SizedBox(height: 16),
                    Text('MTN MoMo / Airtel Money number (optional)',
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _topupPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Leave blank to use your account phone',
                        prefixIcon: Icon(Icons.phone_android),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(

                      onPressed:
                          walletState.isInitiatingTopup ? null : _onTopUp,
                      icon: walletState.isInitiatingTopup
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_to_mobile),
                      label: const Text('Send Mobile Money Prompt'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'You will receive an instant PIN prompt directly on your MTN MoMo or Airtel Money phone. Your balance updates automatically once approved.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withOpacity(0.55),
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),

                // ── Withdraw Tab (Drivers Only) ─────────────────────────────
                if (widget.isDriver)
                  ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'Amount to withdraw (Min UGX 5,000)',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _withdrawAmountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: const InputDecoration(
                          prefixText: 'UGX ',
                          border: OutlineInputBorder(),
                          hintText: 'e.g. 15000',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Recipient MoMo / Airtel number (optional)',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _withdrawPhoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Leave blank to send to your account phone',
                          prefixIcon: Icon(Icons.phone_android),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed:
                            walletState.isWithdrawing ? null : _onWithdraw,
                        icon: walletState.isWithdrawing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.payments_outlined),
                        label: const Text('Withdraw to Mobile Money'),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Funds are sent directly to your MTN MoMo or Airtel Money account. Keep at least UGX 3,000 in your wallet to stay online for rides.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withOpacity(0.55),
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),

                // ── History Tab ─────────────────────────────────────────────
                walletState.isLoadingTransactions
                    ? const Center(child: CircularProgressIndicator())
                    : walletState.transactions.isEmpty
                        ? Center(
                            child: Text(
                              'No transactions yet',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withOpacity(0.4),
                                  ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            itemCount: walletState.transactions.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) => _TxnTile(
                              txn: walletState.transactions[i],
                              formatUgx: _formatUgx,
                            ),
                          ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TxnTile extends StatelessWidget {
  const _TxnTile({
    required this.txn,
    required this.formatUgx,
  });

  final WalletTransaction txn;
  final String Function(int) formatUgx;

  @override
  Widget build(BuildContext context) {
    final isCredit = txn.isCredit;
    final color =
        isCredit ? Colors.green.shade700 : Colors.red.shade700;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 2,
      ),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withOpacity(0.12),
        child: Icon(
          isCredit ? Icons.add : Icons.remove,
          color: color,
          size: 18,
        ),
      ),
      title: Text(
        txn.description ?? txn.type.replaceAll('_', ' '),
        style: Theme.of(context).textTheme.bodyMedium,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        txn.status,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${isCredit ? '+' : '-'}UGX ${formatUgx(txn.amountUgx)}',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (txn.balanceAfterUgx != null)
            Text(
              'Bal: UGX ${formatUgx(txn.balanceAfterUgx!)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.4),
                  ),
            ),
        ],
      ),
    );
  }
}
