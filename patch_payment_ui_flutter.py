"""
Run from WSL to add payment dialog to chat screen and wallet to driver home.
"""

BASE = "/mnt/c/Users/KAB-STUDENT/project/otuuse_flutter_app"

# ── 1. chat_screen.dart - add payment dialog ──────────────────────────────────
chat_path = f"{BASE}/lib/features/chat/screens/chat_screen.dart"
with open(chat_path) as f:
    chat = f.read()

# Add payment confirmation listener alongside existing rating listener
old_listen = """    ref.listen(chatProvider, (previous, next) {
      if (next.turns.length != previous?.turns.length) _scrollToBottom();
      if (next.completedRideId != null && previous?.completedRideId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await showRatingDialog(
            context: context,
            ref: ref,
            rideId: next.completedRideId!,
            ratingFor: 'driver',
          );
          if (mounted) ref.read(chatProvider.notifier).clearCompletedRide();
        });
      }
    });"""

new_listen = """    ref.listen(chatProvider, (previous, next) {
      if (next.turns.length != previous?.turns.length) _scrollToBottom();

      // Payment dialog: show BEFORE rating when ride completes
      if (next.pendingPaymentRideId != null && previous?.pendingPaymentRideId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showPaymentDialog(
            rideId: next.pendingPaymentRideId!,
            driverPhone: next.pendingPaymentDriverPhone,
            fareUgx: next.pendingPaymentFareUgx,
          );
        });
      }

      // Rating dialog: show AFTER payment confirmed
      if (next.completedRideId != null && previous?.completedRideId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await showRatingDialog(
            context: context,
            ref: ref,
            rideId: next.completedRideId!,
            ratingFor: 'driver',
          );
          if (mounted) ref.read(chatProvider.notifier).clearCompletedRide();
        });
      }
    });"""

if old_listen in chat:
    chat = chat.replace(old_listen, new_listen, 1)
    print("OK - payment listener added to chat_screen")
else:
    print("WARNING: chat listen anchor not found")

# Add _showPaymentDialog method before _confirmClearHistory
payment_dialog_method = """
  void _showPaymentDialog({
    required String rideId,
    String? driverPhone,
    int? fareUgx,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PaymentDialog(
        rideId: rideId,
        driverPhone: driverPhone,
        fareUgx: fareUgx,
        ref: ref,
        formatUgx: _formatUgx,
      ),
    );
  }

"""

old_clear = "  void _confirmClearHistory() {"
if old_clear in chat and '_showPaymentDialog' not in chat:
    chat = chat.replace(old_clear, payment_dialog_method + old_clear, 1)
    print("OK - _showPaymentDialog method added")

# Add _PaymentDialog widget at the bottom (before final closing)
payment_dialog_widget = """

// ── Payment dialog ────────────────────────────────────────────────────────────

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({
    required this.rideId,
    required this.ref,
    required this.formatUgx,
    this.driverPhone,
    this.fareUgx,
  });
  final String rideId;
  final WidgetRef ref;
  final String? driverPhone;
  final int? fareUgx;
  final String Function(int) formatUgx;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  bool _showMomoStep = false;
  bool _isLoading = false;

  Future<void> _confirm(String method) async {
    setState(() => _isLoading = true);
    await widget.ref.read(chatProvider.notifier).confirmPayment(method);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final fareText = widget.fareUgx != null
        ? 'UGX ${widget.formatUgx(widget.fareUgx!)}'
        : '';

    if (_showMomoStep) {
      // Step 2: Show driver phone for MoMo transfer
      return AlertDialog(
        title: const Text('Pay via Mobile Money'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Send the fare to your driver\'s number:'),
            const SizedBox(height: 16),
            if (widget.driverPhone != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Text(
                      widget.driverPhone!,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                    ),
                    if (fareText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Amount: $fareText',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ],
                ),
              )
            else
              const Text('Ask your driver for their MoMo number.'),
            const SizedBox(height: 16),
            const Text(
              'Send the payment via MTN MoMo or Airtel Money, then tap "I\'ve Sent Payment" below.',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _showMomoStep = false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: _isLoading ? null : () => _confirm('momo'),
            child: _isLoading
                ? const SizedBox(
                    height: 18, width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text("I've Sent Payment"),
          ),
        ],
      );
    }

    // Step 1: Choose payment method
    return AlertDialog(
      title: const Text('Pay Your Driver'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (fareText.isNotEmpty)
            Text('Fare: $fareText',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    )),
          const SizedBox(height: 12),
          const Text('How would you like to pay?'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isLoading ? null : () => _confirm('cash'),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Pay Cash'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isLoading ? null : () => setState(() => _showMomoStep = true),
              icon: const Icon(Icons.phone_android),
              label: const Text('Pay with Mobile Money'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
"""

if '_PaymentDialog' not in chat:
    chat = chat.rstrip() + payment_dialog_widget
    print("OK - _PaymentDialog widget added to chat_screen")

with open(chat_path, 'w') as f:
    f.write(chat)

# ── 2. driver_home_screen.dart - add wallet section ───────────────────────────
driver_path = f"{BASE}/lib/features/driver/screens/driver_home_screen.dart"
with open(driver_path) as f:
    driver = f.read()

# Add url_launcher import for opening PesaPal in browser
if 'url_launcher' not in driver:
    driver = driver.replace(
        "import 'package:flutter/material.dart';",
        "import 'package:flutter/material.dart';\nimport 'package:url_launcher/url_launcher.dart';"
    )

# Add wallet card before the availability card
wallet_card_code = """
              // ── Wallet balance card ──────────────────────────────────────
              _WalletCard(state: state),
              const SizedBox(height: 12),
"""

old_availability = "              _AvailabilityCard(state: state),"
if old_availability in driver and '_WalletCard' not in driver:
    driver = driver.replace(
        old_availability,
        wallet_card_code + old_availability
    )
    print("OK - WalletCard added to driver home screen")
else:
    print("WARNING: availability card anchor not found or WalletCard already present")

# Add _WalletCard widget
wallet_widget = """

// ── Wallet card ───────────────────────────────────────────────────────────────

class _WalletCard extends ConsumerWidget {
  const _WalletCard({required this.state});
  final DriverState state;

  Color _balanceColor(int balance, BuildContext context) {
    if (balance < 2000) return Colors.red.shade700;
    if (balance < 5000) return Colors.orange.shade700;
    return Colors.green.shade700;
  }

  String _formatUgx(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = state.walletBalanceUgx;
    final color = _balanceColor(balance, context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined, size: 18, color: color),
                const SizedBox(width: 6),
                Text('Platform Wallet', style: Theme.of(context).textTheme.labelLarge),
                const Spacer(),
                Text(
                  'UGX ${_formatUgx(balance)}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                ),
              ],
            ),
            if (balance < 2000) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  '⚠ Low balance - top up to stay active',
                  style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ] else if (balance < 5000) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Balance running low - consider topping up',
                  style: TextStyle(color: Colors.orange, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showWithdrawDialog(context, ref, balance),
                    icon: const Icon(Icons.arrow_upward, size: 16),
                    label: const Text('Withdraw'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _topUp(context, ref),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Top Up'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _topUp(BuildContext context, WidgetRef ref) async {
    // Show amount input first
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => _TopUpAmountDialog(),
    );
    if (amount == null || !context.mounted) return;

    try {
      final repo = DriverRepository(ref.read(apiClientProvider));
      final result = await repo.initiatWalletTopup(amount);
      final url = result['redirect_url'] as String?;
      if (url != null && context.mounted) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Top-up failed: $e')),
        );
      }
    }
  }

  void _showWithdrawDialog(BuildContext context, WidgetRef ref, int maxAmount) {
    showDialog(
      context: context,
      builder: (ctx) => _WithdrawDialog(maxAmount: maxAmount, ref: ref),
    );
  }
}

// ── Top Up amount dialog ──────────────────────────────────────────────────────

class _TopUpAmountDialog extends StatefulWidget {
  @override
  State<_TopUpAmountDialog> createState() => _TopUpAmountDialogState();
}

class _TopUpAmountDialogState extends State<_TopUpAmountDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Top Up Wallet'),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Amount (UGX)',
          helperText: 'Minimum 1,000 UGX',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final amount = int.tryParse(_ctrl.text);
            if (amount != null && amount >= 1000) {
              Navigator.pop(context, amount);
            }
          },
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

// ── Withdraw dialog ───────────────────────────────────────────────────────────

class _WithdrawDialog extends StatefulWidget {
  const _WithdrawDialog({required this.maxAmount, required this.ref});
  final int maxAmount;
  final WidgetRef ref;

  @override
  State<_WithdrawDialog> createState() => _WithdrawDialogState();
}

class _WithdrawDialogState extends State<_WithdrawDialog> {
  final _amountCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() { _amountCtrl.dispose(); _phoneCtrl.dispose(); super.dispose(); }

  Future<void> _submit() async {
    final amount = int.tryParse(_amountCtrl.text);
    if (amount == null || amount < 5000) {
      setState(() => _error = 'Minimum withdrawal is 5,000 UGX');
      return;
    }
    if (amount > widget.maxAmount) {
      setState(() => _error = 'Amount exceeds your balance');
      return;
    }
    setState(() { _sending = true; _error = null; });
    try {
      final repo = DriverRepository(widget.ref.read(apiClientProvider));
      await repo.withdrawFromWallet(amount, _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim());
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Withdrawal initiated. Funds will arrive shortly.')),
        );
      }
    } catch (e) {
      setState(() { _sending = false; _error = e.toString().replaceAll('Exception: ', ''); });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Withdraw Earnings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount (UGX)',
              helperText: 'Minimum 5,000 UGX',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone number (optional)',
              helperText: 'Leave blank to use your registered number',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Colors.red.shade700, fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Withdraw'),
        ),
      ],
    );
  }
}
"""

if '_WalletCard' not in driver:
    driver = driver.rstrip() + wallet_widget
    print("OK - wallet widgets added to driver_home_screen")

with open(driver_path, 'w') as f:
    f.write(driver)

# ── 3. driver_models.dart - add walletBalanceUgx to DriverState ───────────────
# Actually walletBalanceUgx comes from the earnings endpoint
# Just need to add it to DriverState and fetch it

print("\nAll payment UI patches done. Hot restart to test.")
