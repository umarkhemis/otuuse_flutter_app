

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../data/admin_models.dart';
import '../providers/admin_provider.dart';
import 'admin_audit_screen.dart';
import 'admin_rides_screen.dart';
import 'admin_wallet_screen.dart';
import 'driver_detail_sheet.dart';

class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Otuuse Admin'),
          actions: [
            if (ref.watch(authProvider).session?.isSuperAdmin == true)
              IconButton(
                icon: const Icon(Icons.admin_panel_settings_outlined),
                tooltip: 'Create Admin',
                onPressed: () => _showCreateAdminDialog(context, ref),
              ),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (value) {
                final Widget screen = switch (value) {
                  'rides' => const AdminRidesScreen(),
                  'wallet' => const AdminWalletScreen(),
                  _ => const AdminAuditScreen(),
                };
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => screen));
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rides', child: Text('Rides')),
                PopupMenuItem(value: 'wallet', child: Text('Commission wallet')),
                PopupMenuItem(value: 'audit', child: Text('Audit log')),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
              onPressed: () {
                ref.read(adminProvider.notifier).loadDashboard();
                ref.read(adminProvider.notifier).loadDrivers();
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authProvider.notifier).logout(),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.dashboard_outlined), text: 'Overview'),
              Tab(icon: Icon(Icons.people_outline), text: 'Drivers'),
              Tab(icon: Icon(Icons.local_shipping_outlined), text: 'Deliveries'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _OverviewTab(),
            _DriversTab(),
            _DeliveriesTab(),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// OVERVIEW TAB
// -----------------------------------------------------------------------------

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  String _formatUgx(int n) {
    final s = n.toString();
    final buf = StringBuffer();

    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);

      if (fromEnd > 1 && fromEnd % 3 == 1) {
        buf.write(',');
      }
    }

    return buf.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminProvider);

    if (state.isLoadingStats) {
      return const Center(child: CircularProgressIndicator());
    }

    final stats = state.stats;

    if (stats == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(state.errorMessage ?? 'Failed to load dashboard'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  ref.read(adminProvider.notifier).loadDashboard(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(adminProvider.notifier).loadDashboard(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Today\'s snapshot',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.6,
            children: [
              _StatCard(
                icon: Icons.directions_bike,
                label: 'Drivers Online',
                value: '${stats.driversOnlineNow}',
                color: Colors.green,
              ),
              _StatCard(
                icon: Icons.people,
                label: 'Active Drivers',
                value: '${stats.totalActiveDrivers}',
                color: Colors.blue,
              ),
              _StatCard(
                icon: Icons.route,
                label: 'Active Rides',
                value: '${stats.activeRidesNow}',
                color: Colors.orange,
              ),
              _StatCard(
                icon: Icons.check_circle_outline,
                label: 'Rides Today',
                value: '${stats.ridesCompletedToday}',
                color: Colors.teal,
              ),
              _StatCard(
                icon: Icons.payments_outlined,
                label: 'Revenue Today',
                value: 'UGX ${_formatUgx(stats.revenueToday)}',
                color: Colors.purple,
              ),
              _StatCard(
                icon: Icons.inbox_outlined,
                label: 'Pending Deliveries',
                value: '${stats.pendingDeliveries}',
                color: stats.pendingDeliveries > 0
                    ? Colors.red
                    : Colors.grey,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// STAT CARD
// -----------------------------------------------------------------------------

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 22),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DRIVERS TAB
// -----------------------------------------------------------------------------

class _DriversTab extends ConsumerWidget {
  const _DriversTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminProvider);

    return Scaffold(
      body: state.isLoadingDrivers
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () =>
                  ref.read(adminProvider.notifier).loadDrivers(),
              child: state.drivers.isEmpty
                  ? const Center(child: Text('No drivers yet'))
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: state.drivers.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 8),
                      itemBuilder: (_, i) => _DriverCard(
                        driver: state.drivers[i],
                        isPendingAction:
                            state.pendingActionDriverId ==
                                state.drivers[i].userId,
                      ),
                    ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showOnboardSheet(context, ref),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Onboard Driver'),
      ),
    );
  }

  void _showOnboardSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _OnboardDriverSheet(),
    );
  }
}

// -----------------------------------------------------------------------------
// DRIVER CARD
// -----------------------------------------------------------------------------

class _DriverCard extends ConsumerWidget {
  const _DriverCard({
    required this.driver,
    required this.isPendingAction,
  });

  final DriverListItem driver;
  final bool isPendingAction;

  Color _availabilityColor(String availability) {
    switch (availability) {
      case 'online':
        return Colors.green;
      case 'on_ride':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(adminProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        driver.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        driver.phoneNumber,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _availabilityColor(driver.availability)
                        .withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    driver.availability.replaceAll('_', ' '),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _availabilityColor(driver.availability),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.star,
                  size: 14,
                  color: Colors.amber.shade700,
                ),
                const SizedBox(width: 3),
                Text(
                  driver.rating.toStringAsFixed(1),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.directions_bike,
                  size: 14,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.5),
                ),
                const SizedBox(width: 3),
                Text(
                  '${driver.totalRides} rides',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
              ],
            ),
            if (!driver.documentsVerified) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.warning_amber_outlined,
                    size: 14,
                    color: Colors.orange.shade700,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Documents pending verification',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.orange.shade700,
                        ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            isPendingAction
                ? const Center(
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Row(
                    children: [
                      if (driver.isActive)
                        OutlinedButton(
                          onPressed: () =>
                              notifier.suspendDriver(driver.userId),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                          ),
                          child: const Text('Suspend'),
                        )
                      else
                        FilledButton(
                          onPressed: () =>
                              notifier.reinstateDriver(driver.userId),
                          child: const Text('Reinstate'),
                        ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => showDriverDetailSheet(context, driver),
                        child: const Text('Documents & strikes'),
                      ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DRIVER ONBOARDING
// -----------------------------------------------------------------------------

class _OnboardDriverSheet extends ConsumerStatefulWidget {
  const _OnboardDriverSheet();

  @override
  ConsumerState<_OnboardDriverSheet> createState() =>
      _OnboardDriverSheetState();
}

class _OnboardDriverSheetState
    extends ConsumerState<_OnboardDriverSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  // Subscription controls are temporarily hidden.
  // Keep the existing one-month backend onboarding default.
  static const int _defaultSubscriptionMonths = 1;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final result =
        await ref.read(adminProvider.notifier).onboardDriver(
              phoneNumber: _phoneCtrl.text.trim(),
              name: _nameCtrl.text.trim(),
              initialPin: _pinCtrl.text.trim(),
              subscriptionMonths: _defaultSubscriptionMonths,
            );

    if (result != null && mounted) {
      Navigator.pop(context);
      _showInviteCodeDialog(context, result);
    }
  }

  void _showInviteCodeDialog(BuildContext ctx, OnboardResult result) {
    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Driver Onboarded'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${result.message}\n'),
            Text(
              'Driver: ${result.phoneNumber}',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            const Text('Invite code:'),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    result.inviteCode,
                    style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                          letterSpacing: 4,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy),
                    tooltip: 'Copy',
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: result.inviteCode),
                      );
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Invite code copied'),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Share this code with ${_nameCtrl.text}. '
              'They will use it when setting up their account.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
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
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminProvider);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    'Onboard New Driver',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (state.errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    state.errorMessage!,
                    style: TextStyle(color: Colors.red.shade900),
                  ),
                ),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  hintText: '+256...',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().length < 8) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _pinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Initial PIN (4-6 digits)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.length < 4) {
                    return 'PIN must be 4-6 digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: state.isOnboarding ? null : _submit,
                child: state.isOnboarding
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Create Driver Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DELIVERIES TAB
// -----------------------------------------------------------------------------

class _DeliveriesTab extends ConsumerWidget {
  const _DeliveriesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminProvider);

    if (state.isLoadingDeliveries) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.deliveries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_shipping_outlined,
              size: 48,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withOpacity(0.3),
            ),
            const SizedBox(height: 12),
            Text(
              'No delivery requests yet',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.5),
                  ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(adminProvider.notifier).loadDeliveries(),
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: state.deliveries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) =>
            _DeliveryCard(delivery: state.deliveries[i]),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DELIVERY CARD
// -----------------------------------------------------------------------------

class _DeliveryCard extends ConsumerWidget {
  const _DeliveryCard({required this.delivery});

  final DeliveryListItem delivery;

  Color _statusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'under_review':
        return Colors.deepOrange;
      case 'negotiating':
        return Colors.teal;
      case 'assigned':
      case 'confirmed':
        return Colors.blue;
      case 'in_progress':
        return Colors.purple;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _fmt(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day}/${dt.month} '
          '${dt.hour.toString().padLeft(2, "0")}:'
          '${dt.minute.toString().padLeft(2, "0")}';
    } catch (_) {
      return iso.substring(0, iso.length > 16 ? 16 : iso.length);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOpen = delivery.status == 'pending' ||
        delivery.status == 'under_review' ||
        delivery.status == 'negotiating' ||
        delivery.status == 'assigned' ||
        delivery.status == 'confirmed' ||
        delivery.status == 'in_progress';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    delivery.itemDescription,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(delivery.status).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    delivery.status.replaceAll('_', ' ').toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _statusColor(delivery.status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${delivery.passengerName} · ${delivery.passengerPhone}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              _fmt(delivery.createdAt),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.location_on,
                  size: 14,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    delivery.pickupName,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.location_on,
                  size: 14,
                  color: Colors.red.shade400,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    delivery.dropoffName,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (isOpen) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                    ),
                    builder: (_) => _DeliveryReplySheet(
                      delivery: delivery,
                      ref: ref,
                    ),
                  ),
                  icon: const Icon(Icons.reply, size: 18),
                  label: const Text('Reply to Passenger'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DELIVERY REPLY SHEET
// -----------------------------------------------------------------------------

class _DeliveryReplySheet extends StatefulWidget {
  const _DeliveryReplySheet({
    required this.delivery,
    required this.ref,
  });

  final DeliveryListItem delivery;
  final WidgetRef ref;

  @override
  State<_DeliveryReplySheet> createState() => _DeliveryReplySheetState();
}

class _DeliveryReplySheetState extends State<_DeliveryReplySheet> {
  final _ctrl = TextEditingController();
  final _picker = ImagePicker();

  String? _status;
  bool _sending = false;
  String? _error;

  List<int>? _photoBytes;
  String? _photoFilename;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final img = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 85,
    );

    if (img == null) return;

    final bytes = await img.readAsBytes();

    if (!mounted) return;

    setState(() {
      _photoBytes = bytes;
      _photoFilename =
          img.name.isNotEmpty ? img.name : 'admin_photo.jpg';
    });
  }

  Future<void> _submit() async {
    if (_ctrl.text.trim().isEmpty) {
      setState(() => _error = 'Please type a message');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    if (_photoBytes != null) {
      try {
        await widget.ref
            .read(adminProvider.notifier)
            .uploadDeliveryPhoto(
              widget.delivery.id,
              _photoBytes!,
              _photoFilename ?? 'photo.jpg',
            );
      } catch (_) {
        // Photo upload is optional. Continue with the text reply.
      }
    }

    final ok = await widget.ref
        .read(adminProvider.notifier)
        .replyToDelivery(
          widget.delivery.id,
          _ctrl.text.trim(),
          _status,
        );

    if (!mounted) return;

    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reply sent to passenger')),
      );
    } else {
      setState(() {
        _sending = false;
        _error = 'Failed. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Reply to Passenger',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Text(
              'Delivery: ${widget.delivery.itemDescription}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              'From: ${widget.delivery.passengerName} '
              '(${widget.delivery.passengerPhone})',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: Colors.red.shade900),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _ctrl,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Type your message...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Update status:',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(width: 12),
                DropdownButton<String?>(
                  value: _status,
                  hint: const Text('No change'),
                  items: const [
                    DropdownMenuItem(
                      value: null,
                      child: Text('No change'),
                    ),
                    DropdownMenuItem(
                      value: 'under_review',
                      child: Text('Under review'),
                    ),
                    DropdownMenuItem(
                      value: 'negotiating',
                      child: Text('Negotiating'),
                    ),
                    DropdownMenuItem(
                      value: 'assigned',
                      child: Text('Assigned'),
                    ),
                    DropdownMenuItem(
                      value: 'confirmed',
                      child: Text('Confirmed'),
                    ),
                    DropdownMenuItem(
                      value: 'in_progress',
                      child: Text('In Progress'),
                    ),
                    DropdownMenuItem(
                      value: 'completed',
                      child: Text('Completed'),
                    ),
                    DropdownMenuItem(
                      value: 'cancelled',
                      child: Text('Cancelled'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _status = v),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _sending ? null : _pickPhoto,
              icon: const Icon(Icons.attach_file, size: 18),
              label: Text(
                _photoBytes != null
                    ? 'Photo selected ✓'
                    : 'Attach photo (optional)',
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _sending ? null : _submit,
              child: _sending
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Send Reply'),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// CREATE ADMIN DIALOG
// -----------------------------------------------------------------------------

void _showCreateAdminDialog(BuildContext context, WidgetRef ref) {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        bool sending = false;
        String? error;

        return AlertDialog(
          title: const Text('Create Admin Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number (e.g. +256...)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                decoration: const InputDecoration(
                  labelText: 'Initial password (optional)',
                  helperText:
                      'Leave blank to auto-generate. They must change it on first login',
                  border: OutlineInputBorder(),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty ||
                          phoneCtrl.text.trim().isEmpty) {
                        setState(() {
                          error = 'Name and phone are required';
                        });
                        return;
                      }

                      if (passCtrl.text.isNotEmpty &&
                          passCtrl.text.length < 6) {
                        setState(() {
                          error = 'Password must be at least 6 characters';
                        });
                        return;
                      }

                      setState(() {
                        sending = true;
                        error = null;
                      });

                      try {
                        final client = ref.read(apiClientProvider);

                        final res = await client.dio.post(
                          '/admin/create-admin',
                          data: {
                            'name': nameCtrl.text.trim(),
                            'phone_number': phoneCtrl.text.trim(),
                            if (passCtrl.text.isNotEmpty)
                              'initial_password': passCtrl.text,
                          },
                        );

                        if (ctx.mounted) {
                          Navigator.pop(ctx);

                          final generated = res.data is Map
                              ? res.data['initial_password'] as String?
                              : null;
                          if (generated != null) {
                            showDialog(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text('Temporary password'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Share this with ${nameCtrl.text}. '
                                      'It is shown only once.',
                                    ),
                                    const SizedBox(height: 12),
                                    SelectableText(
                                      generated,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            );
                          }

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Admin account created for ${nameCtrl.text}',
                              ),
                            ),
                          );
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
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Create'),
            ),
          ],
        );
      },
    ),
  );
}
