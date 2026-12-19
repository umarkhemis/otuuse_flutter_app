
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../rating/screens/rating_dialog.dart';
import '../data/driver_models.dart';
import '../data/driver_repository.dart';
import '../providers/driver_provider.dart';
import 'driver_documents_sheet.dart';

class DriverHomeScreen extends ConsumerWidget {
  const DriverHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(driverProvider);

    ref.listen(driverProvider, (previous, next) {
      if (next.completedRideId != null && previous?.completedRideId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await showRatingDialog(
            context: context,
            ref: ref,
            rideId: next.completedRideId!,
            ratingFor: 'passenger',
          );
          ref.read(driverProvider.notifier).clearCompletedRide();
        });
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Otuuse Driver'),
        actions: [
          IconButton(
            icon: const Icon(Icons.badge_outlined),
            tooltip: 'Documents',
            onPressed: () => showDriverDocumentsSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    state.errorMessage!,
                    style: TextStyle(color: Colors.red.shade900),
                  ),
                ),

              // ── Wallet balance card ──────────────────────────────────────
              _WalletCard(state: state),
              const SizedBox(height: 12),
              _AvailabilityCard(state: state),
              if (state.locationError != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_off_outlined,
                          size: 16, color: Colors.orange.shade800),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.locationError!,
                          style: TextStyle(
                              fontSize: 12, color: Colors.orange.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (state.isOnline)
                Expanded(
                  child: state.activeRide != null
                      ? _RideCard(ride: state.activeRide!, state: state)
                      : const _WaitingView(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Availability toggle ───────────────────────────────────────────────────────

class _AvailabilityCard extends ConsumerWidget {
  const _AvailabilityCard({required this.state});
  final DriverState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = state.isOnline;
    final loading = state.isTogglingAvailability;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnline ? Colors.green : Colors.grey.shade400,
                boxShadow: isOnline
                    ? [
                        BoxShadow(
                          color: Colors.green.withOpacity(0.4),
                          blurRadius: 6,
                          spreadRadius: 2,
                        )
                      ]
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isOnline ? 'You are online' : 'You are offline',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    isOnline
                        ? 'Accepting ride requests'
                        : state.walletBalanceUgx < 3000
                            ? 'Top up wallet to go online (min UGX 3,000)'
                            : 'Tap to start receiving rides',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: !isOnline && state.walletBalanceUgx < 3000
                          ? Colors.red.shade700
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            loading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Tooltip(
                    message: state.walletBalanceUgx < 3000 && !isOnline
                        ? 'Top up your wallet to go online (min UGX 3,000)'
                        : '',
                    child: Switch(
                      value: isOnline,
                      onChanged: state.walletBalanceUgx < 3000 && !isOnline
                          ? null  // disabled - grayed out
                          : (_) => ref.read(driverProvider.notifier).toggleAvailability(),
                    ),
                  )
          ],
        ),
      ),
    );
  }
}

// ── Waiting state ─────────────────────────────────────────────────────────────

class _WaitingView extends StatelessWidget {
  const _WaitingView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.directions_bike,
            size: 72,
            color:
                Theme.of(context).colorScheme.primary.withOpacity(0.25),
          ),
          const SizedBox(height: 20),
          Text(
            'Waiting for a ride...',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.5),
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'You will see a ride request here when one is dispatched',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.35),
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Active ride card ──────────────────────────────────────────────────────────

class _RideCard extends ConsumerWidget {
  const _RideCard({required this.ride, required this.state});
  final ActiveRide ride;
  final DriverState state;

  String get _statusLabel {
    switch (ride.status) {
      case 'matched':
        return 'New Ride Request';
      case 'accepted':
        return 'Ride Accepted';
      case 'driver_arriving':
        return 'At Pickup Point';
      case 'in_progress':
        return 'Ride in Progress';
      default:
        return ride.status;
    }
  }

  Color _statusColor(BuildContext context) {
    switch (ride.status) {
      case 'matched':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      case 'driver_arriving':
        return Colors.purple;
      case 'in_progress':
        return Colors.green;
      default:
        return Theme.of(context).colorScheme.primary;
    }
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(driverProvider.notifier);
    final loading = state.isPerformingAction;
    final statusColor = _statusColor(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Status + fare row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'UGX ${_formatUgx(ride.estimatedFareUgx)}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Passenger name + phone
            Row(
              children: [
                const Icon(Icons.person_outline, size: 18),
                const SizedBox(width: 8),
                Text(
                  ride.passengerName,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            if (ride.passengerPhone.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.phone_outlined,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    ride.passengerPhone,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),

            // Route box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  _RouteRow(
                    icon: Icons.trip_origin,
                    label: 'From',
                    name: ride.pickupName,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 9),
                    child: SizedBox(
                      height: 14,
                      child: VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withOpacity(0.2),
                      ),
                    ),
                  ),
                  _RouteRow(
                    icon: Icons.location_on,
                    label: 'To',
                    name: ride.dropoffName,
                  ),
                ],
              ),
            ),

            // Distance / duration
            if (ride.estimatedDistanceKm != null) ...[
              const SizedBox(height: 8),
              Text(
                [
                  '${ride.estimatedDistanceKm!.toStringAsFixed(1)} km',
                  if (ride.estimatedDurationMinutes != null)
                    '${ride.estimatedDurationMinutes!.round()} min',
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),

            // Action buttons - change based on current status
            if (ride.status == 'matched') ...[
              FilledButton(
                onPressed: loading
                    ? null
                    : () => notifier.performAction('accept'),
                child: loading
                    ? const _ButtonSpinner()
                    : const Text('Accept Ride'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: loading
                    ? null
                    : () => notifier.performAction('decline'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700),
                child: const Text('Decline'),
              ),
            ] else if (ride.status == 'accepted') ...[
              FilledButton(
                onPressed: loading
                    ? null
                    : () => notifier.performAction('arrived'),
                child: loading
                    ? const _ButtonSpinner()
                    : const Text("I've Arrived at Pickup"),
              ),
            ] else if (ride.status == 'driver_arriving') ...[
              FilledButton(
                onPressed: loading
                    ? null
                    : () => notifier.performAction('start'),
                child: loading
                    ? const _ButtonSpinner()
                    : const Text('Start Ride'),
              ),
            ] else if (ride.status == 'in_progress') ...[
              FilledButton(
                onPressed: loading
                    ? null
                    : () => notifier.performAction('complete'),
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade700),
                child: loading
                    ? const _ButtonSpinner()
                    : const Text('Complete Ride'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RouteRow extends StatelessWidget {
  const _RouteRow({
    required this.icon,
    required this.label,
    required this.name,
  });
  final IconData icon;
  final String label;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon,
            size: 18,
            color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Expanded(
          child: Text(
            name,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 18,
        width: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.white,
        ),
      );
}

// ── Wallet card ───────────────────────────────────────────────────────────────

class _WalletCard extends ConsumerWidget {
  const _WalletCard({required this.state});
  final DriverState state;

  Color _balanceColor(int balance) {
    if (balance < 2000) return Colors.red.shade700;
    if (balance < 5000) return Colors.orange.shade700;
    return Colors.green.shade700;
  }

  String _fmt(int n) {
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
    final color = _balanceColor(balance);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.account_balance_wallet_outlined, size: 18, color: color),
              const SizedBox(width: 6),
              Text('Platform Wallet',
                  style: Theme.of(context).textTheme.labelLarge),
              const Spacer(),
              Text('UGX ${_fmt(balance)}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold, color: color)),
            ]),
            if (balance < 2000) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6)),
                child: const Text('Low balance - top up to stay active',
                    style: TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ] else if (balance < 5000) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(6)),
                child: const Text('Balance running low - consider topping up',
                    style: TextStyle(color: Colors.orange, fontSize: 12)),
              ),
            ],
            const SizedBox(height: 12),
            Row(children: [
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
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _topUp(BuildContext context, WidgetRef ref) async {
    final amountController = TextEditingController();

    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Top Up Wallet'),
        content: TextField(
          controller: amountController,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Amount (UGX)',
            helperText: 'Enter between UGX 1,000 and UGX 5,000,000',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(amountController.text.trim());
              if (value != null && value >= 1000 && value <= 5000000) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    amountController.dispose();

    if (amount == null || !context.mounted) return;

    try {
      final repository = DriverRepository(ref.read(apiClientProvider));
      final result = await repository.initiatWalletTopup(amount);

      if (!context.mounted) return;

      final status = (result['status'] as String? ?? 'pending').toLowerCase();
      final message = result['message'] as String? ??
          'Your payment request was submitted. Check your phone for the Mobile Money prompt.';
      final reference = result['reference'] as String?;
      final phoneNumber = result['phone_number'] as String?;
      final isPending = status == 'pending';

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(
            isPending ? Icons.phone_android : Icons.info_outline,
            size: 42,
            color: Theme.of(dialogContext).colorScheme.primary,
          ),
          title: Text(isPending ? 'Payment Request Sent' : 'Top-up Status'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              const SizedBox(height: 12),
              Text(
                'Amount: UGX ${_formatUgx(amount)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (phoneNumber != null && phoneNumber.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Phone: $phoneNumber'),
              ],
              if (reference != null && reference.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(
                  'Reference: $reference',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
              if (isPending) ...[
                const SizedBox(height: 12),
                Text(
                  'Your wallet balance will update after the payment provider confirms the transaction.',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      final message = error
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('DioException [bad response]: ', '');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Top-up failed: $message'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  String _formatUgx(int amount) {
    final digits = amount.toString();
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      buffer.write(digits[index]);
      final remaining = digits.length - index - 1;
      if (remaining > 0 && remaining % 3 == 0) buffer.write(',');
    }
    return buffer.toString();
  }

  void _showWithdrawDialog(
      BuildContext context, WidgetRef ref, int maxAmount) {
    final amountCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          String? error;
          bool sending = false;
          return AlertDialog(
            title: const Text('Withdraw Earnings'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Amount (UGX)',
                      helperText: 'Minimum 5,000 UGX',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Phone (optional)',
                      helperText: 'Leave blank to use registered number',
                      border: OutlineInputBorder()),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!,
                      style: TextStyle(
                          color: Colors.red.shade700, fontSize: 12)),
                ],
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: sending
                    ? null
                    : () async {
                        final amount = int.tryParse(amountCtrl.text);
                        if (amount == null || amount < 5000) {
                          setState(() => error = 'Minimum 5,000 UGX');
                          return;
                        }
                        if (amount > maxAmount) {
                          setState(() => error = 'Exceeds your balance');
                          return;
                        }
                        setState(() => sending = true);
                        try {
                          final repo = DriverRepository(
                              ref.read(apiClientProvider));
                          final phone = phoneCtrl.text.trim().isEmpty
                              ? null
                              : phoneCtrl.text.trim();
                          await repo.withdrawFromWallet(amount, phone);
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Withdrawal initiated successfully')));
                          }
                        } catch (e) {
                          setState(() {
                            sending = false;
                            error = e
                                .toString()
                                .replaceAll('Exception: ', '');
                          });
                        }
                      },
                child: sending
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Withdraw'),
              ),
            ],
          );
        },
      ),
    );
  }
}
