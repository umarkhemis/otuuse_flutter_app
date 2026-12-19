import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/admin_models.dart';
import '../data/admin_repository.dart';

class AdminRidesScreen extends ConsumerStatefulWidget {
  const AdminRidesScreen({super.key});

  @override
  ConsumerState<AdminRidesScreen> createState() => _AdminRidesScreenState();
}

class _AdminRidesScreenState extends ConsumerState<AdminRidesScreen> {
  static const _statuses = [
    'requested',
    'matched',
    'accepted',
    'driver_arriving',
    'in_progress',
    'completed',
    'paid',
    'cancelled',
  ];

  late final AdminRepository _repo =
      AdminRepository(ref.read(apiClientProvider));

  List<AdminRide> _rides = const [];
  String? _status;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rides = await _repo.listRides(status: _status);
      if (!mounted) return;
      setState(() {
        _rides = rides;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is ApiException ? e.message : e.toString();
      });
    }
  }

  String _fmt(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day}/${dt.month} '
          '${dt.hour.toString().padLeft(2, "0")}:'
          '${dt.minute.toString().padLeft(2, "0")}';
    } catch (_) {
      return iso;
    }
  }

  Color _color(String status) {
    switch (status) {
      case 'completed':
      case 'paid':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'in_progress':
      case 'driver_arriving':
        return Colors.purple;
      case 'accepted':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  Future<void> _showTrail(AdminRide ride) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, scroll) => FutureBuilder<RideTrail>(
          future: _repo.getRideTrail(ride.id),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              final e = snap.error!;
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Text(e is ApiException ? e.message : e.toString()),
              );
            }
            final trail = snap.data!;
            if (trail.points.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text('No GPS points were recorded for this ride.'),
              );
            }
            final speeds = trail.points
                .map((p) => p.speedKmh)
                .whereType<double>()
                .toList();
            final maxSpeed = speeds.isEmpty
                ? null
                : speeds.reduce((a, b) => a > b ? a : b);
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'GPS trail: ${trail.pointCount} points',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${_fmt(trail.points.first.recordedAt)} to '
                  '${_fmt(trail.points.last.recordedAt)}'
                  '${maxSpeed != null ? ' · top speed ${maxSpeed.toStringAsFixed(0)} km/h' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                for (final p in trail.points)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '${_fmt(p.recordedAt)}  '
                      '${p.latitude.toStringAsFixed(5)}, '
                      '${p.longitude.toStringAsFixed(5)}'
                      '${p.speedKmh != null ? '  ${p.speedKmh!.toStringAsFixed(0)} km/h' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rides'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Text('Status: '),
                const SizedBox(width: 8),
                DropdownButton<String?>(
                  value: _status,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    for (final s in _statuses)
                      DropdownMenuItem(
                        value: s,
                        child: Text(s.replaceAll('_', ' ')),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _status = v);
                    _load();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!))
                    : _rides.isEmpty
                        ? const Center(child: Text('No rides found'))
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _rides.length,
                              itemBuilder: (context, i) {
                                final r = _rides[i];
                                final fare = r.finalFareUgx ?? r.estimatedFareUgx;
                                return Card(
                                  child: ListTile(
                                    onTap: () => _showTrail(r),
                                    title: Text(
                                      '${r.pickupName} to ${r.dropoffName}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '${_fmt(r.requestedAt)}'
                                      '${fare != null ? ' · UGX $fare' : ''}'
                                      '${r.commissionUgx != null ? ' · commission ${r.commissionUgx}' : ''}',
                                    ),
                                    trailing: Text(
                                      r.status.replaceAll('_', ' '),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _color(r.status),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
