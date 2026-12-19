import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/admin_models.dart';
import '../data/admin_repository.dart';

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  static const _pageSize = 50;

  late final AdminRepository _repo =
      AdminRepository(ref.read(apiClientProvider));

  final List<AuditLogEntry> _entries = [];
  bool _loading = true;
  bool _hasMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _repo.getAuditLog(offset: reset ? 0 : _entries.length);
      if (!mounted) return;
      setState(() {
        if (reset) _entries.clear();
        _entries.addAll(page);
        _hasMore = page.length == _pageSize;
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
      return '${dt.day}/${dt.month}/${dt.year} '
          '${dt.hour.toString().padLeft(2, "0")}:'
          '${dt.minute.toString().padLeft(2, "0")}';
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _load(reset: true),
          ),
        ],
      ),
      body: _entries.isEmpty && _loading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty && _error != null
              ? Center(child: Text(_error!))
              : _entries.isEmpty
                  ? const Center(child: Text('No admin actions recorded yet'))
                  : RefreshIndicator(
                      onRefresh: () => _load(reset: true),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _entries.length + (_hasMore ? 1 : 0),
                        itemBuilder: (context, i) {
                          if (i == _entries.length) {
                            return Padding(
                              padding: const EdgeInsets.all(8),
                              child: Center(
                                child: _loading
                                    ? const CircularProgressIndicator()
                                    : TextButton(
                                        onPressed: _load,
                                        child: const Text('Load more'),
                                      ),
                              ),
                            );
                          }
                          final e = _entries[i];
                          return Card(
                            child: ListTile(
                              title: Text(e.action.replaceAll('_', ' ')),
                              subtitle: Text(
                                '${e.adminName} · ${_fmt(e.createdAt)}'
                                '${e.details != null && e.details!.isNotEmpty ? '\n${e.details}' : ''}',
                              ),
                              isThreeLine:
                                  e.details != null && e.details!.isNotEmpty,
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
