import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/driver_repository.dart';

/// Lets a driver upload their verification documents.
Future<void> showDriverDocumentsSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    builder: (_) => const _DriverDocumentsSheet(),
  );
}

class _DriverDocumentsSheet extends ConsumerStatefulWidget {
  const _DriverDocumentsSheet();

  @override
  ConsumerState<_DriverDocumentsSheet> createState() =>
      _DriverDocumentsSheetState();
}

class _DriverDocumentsSheetState extends ConsumerState<_DriverDocumentsSheet> {
  static const _docTypes = [
    ('national_id', 'National ID'),
    ('license', 'Driving licence'),
    ('registration', 'Vehicle registration'),
  ];

  final Set<String> _uploaded = {};
  String? _busyType;

  Future<void> _upload(String type) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _busyType = type);
    try {
      final bytes = await picked.readAsBytes();
      await DriverRepository(ref.read(apiClientProvider))
          .uploadDocument(type, bytes, picked.name);
      if (!mounted) return;
      setState(() => _uploaded.add(type));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document uploaded for review')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is ApiException ? e.message : e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busyType = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Verification documents',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Upload a clear photo of each document. An admin will review them.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            for (final (type, label) in _docTypes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                subtitle: _uploaded.contains(type)
                    ? Text(
                        'Uploaded this session',
                        style: TextStyle(color: Colors.green.shade700),
                      )
                    : null,
                trailing: _busyType == type
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: _busyType == null ? () => _upload(type) : null,
                        child: Text(_uploaded.contains(type) ? 'Replace' : 'Upload'),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
