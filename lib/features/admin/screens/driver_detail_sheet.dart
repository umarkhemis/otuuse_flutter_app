import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/admin_models.dart';
import '../data/admin_repository.dart';
import '../providers/admin_provider.dart';

/// Documents, verification and strikes for one driver.
Future<void> showDriverDetailSheet(BuildContext context, DriverListItem driver) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DriverDetailSheet(driver: driver),
  );
}

class _DriverDetailSheet extends ConsumerStatefulWidget {
  const _DriverDetailSheet({required this.driver});

  final DriverListItem driver;

  @override
  ConsumerState<_DriverDetailSheet> createState() => _DriverDetailSheetState();
}

class _DriverDetailSheetState extends ConsumerState<_DriverDetailSheet> {
  static const _docTypes = [
    ('national_id', 'National ID'),
    ('license', 'Driving licence'),
    ('registration', 'Vehicle registration'),
  ];

  late final AdminRepository _repo =
      AdminRepository(ref.read(apiClientProvider));

  final _reasonCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  DriverDocuments? _docs;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _msg(Object e) => e is ApiException ? e.message : e.toString();

  String? _urlFor(String type) {
    final d = _docs;
    if (d == null) return null;
    switch (type) {
      case 'national_id':
        return d.nationalIdUrl;
      case 'license':
        return d.licenseUrl;
      default:
        return d.registrationUrl;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final docs = await _repo.getDriverDocuments(widget.driver.userId);
      if (!mounted) return;
      setState(() {
        _docs = docs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _msg(e);
      });
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _view(String title, String url) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 320,
          child: FutureBuilder<List<int>>(
            future: _repo.fetchDocumentBytes(url),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError || (snap.data?.isEmpty ?? true)) {
                return Text(
                  snap.hasError
                      ? _msg(snap.error!)
                      : 'The document could not be loaded.',
                );
              }
              return InteractiveViewer(
                child: Image.memory(
                  Uint8List.fromList(snap.data!),
                  errorBuilder: (_, __, ___) => const Text(
                    'Preview is not available for this file type (for '
                    'example a PDF).',
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _upload(String type) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      await _repo.uploadDriverDocument(
        widget.driver.userId,
        type,
        bytes,
        picked.name,
      );
      if (!mounted) return;
      _toast('Document uploaded');
      ref.read(adminProvider.notifier).loadDrivers();
      await _load();
    } catch (e) {
      if (mounted) _toast(_msg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    setState(() => _busy = true);
    try {
      await _repo.verifyDriverDocuments(widget.driver.userId);
      if (!mounted) return;
      _toast('Documents verified');
      ref.read(adminProvider.notifier).loadDrivers();
      await _load();
    } catch (e) {
      if (mounted) _toast(_msg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _strike() async {
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      _toast('Enter a reason for the strike');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Issue strike?'),
        content: Text('This records a strike against ${widget.driver.name}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Issue strike'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await _repo.issueStrike(
        widget.driver.userId,
        reason,
        _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      _reasonCtrl.clear();
      _notesCtrl.clear();
      _toast('Strike issued');
      ref.read(adminProvider.notifier).loadDrivers();
    } catch (e) {
      if (mounted) _toast(_msg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.driver.name,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(widget.driver.phoneNumber, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            Text('Documents', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(_error!, style: TextStyle(color: Colors.red.shade800))
            else ...[
              for (final (type, label) in _docTypes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(label),
                  subtitle: Text(
                    _urlFor(type) != null ? 'Uploaded' : 'Missing',
                    style: TextStyle(
                      color: _urlFor(type) != null
                          ? Colors.green.shade700
                          : Colors.orange.shade800,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_urlFor(type) != null)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _view(label, _urlFor(type)!),
                          child: const Text('View'),
                        ),
                      TextButton(
                        onPressed: _busy ? null : () => _upload(type),
                        child: Text(_urlFor(type) != null ? 'Replace' : 'Upload'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (_docs?.isVerified == true)
                Row(
                  children: [
                    Icon(Icons.verified, size: 18, color: Colors.green.shade700),
                    const SizedBox(width: 6),
                    const Text('Documents verified'),
                  ],
                )
              else
                FilledButton(
                  onPressed:
                      (_busy || _docs?.allUploaded != true) ? null : _verify,
                  child: const Text('Verify documents'),
                ),
            ],
            const Divider(height: 32),
            Text('Issue a strike', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Reason',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _strike,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
              ),
              child: const Text('Issue strike'),
            ),
          ],
        ),
      ),
    );
  }
}
