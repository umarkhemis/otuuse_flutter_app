import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';

import '../providers/auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  String? _phoneNumber;
  bool _isLoading = false;
  String? _error;

  // After code is returned
  String? _code;
  bool _codeCopied = false;
  // True when the backend delivered the code by SMS instead of returning it.
  bool _sentBySms = false;

  Future<void> _getCode() async {
    if (_phoneNumber == null) {
      setState(() => _error = 'Enter your phone number');
      return;
    }
    setState(() { _isLoading = true; _error = null; });
    try {
      final repo = ref.read(authRepositoryProvider);
      final code = await repo.forgotPassword(_phoneNumber!);
      setState(() {
        _code = code;
        _sentBySms = code.isEmpty;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString().contains('No account')
            ? 'No account found with this number.'
            : e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _copyCode() {
    if (_code == null) return;
    Clipboard.setData(ClipboardData(text: _code!));
    setState(() => _codeCopied = true);
    Future.delayed(const Duration(seconds: 2),
        () { if (mounted) setState(() => _codeCopied = false); });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.lock_reset_outlined,
                    size: 56,
                    color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 12),
                Text(
                  _code == null
                      ? 'Enter your phone number and we\'ll generate a reset code for you.'
                      : _sentBySms
                          ? 'If an account exists for this number, a reset code has been sent by SMS. It expires in 60 minutes.'
                          : 'Your reset code is below. Copy it and use it to set a new password.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withOpacity(0.7)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),

                if (_code == null) ...[
                  // Phone number input
                  IntlPhoneField(
                    initialCountryCode: 'UG',
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (phone) => _phoneNumber = phone.completeNumber,
                  ),
                  const SizedBox(height: 8),
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(_error!,
                          style: TextStyle(color: Colors.red.shade900)),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _isLoading ? null : _getCode,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('Get Reset Code'),
                  ),
                ] else ...[
                  // Code display
                  if (!_sentBySms) ...[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withOpacity(0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2),
                    ),
                    child: Column(
                      children: [
                        Text('Your Reset Code',
                            style: Theme.of(context).textTheme.labelLarge),
                        const SizedBox(height: 8),
                        Text(
                          _code!,
                          style: Theme.of(context)
                              .textTheme
                              .displayMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 8,
                                color:
                                    Theme.of(context).colorScheme.primary,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text('Valid for 60 minutes',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withOpacity(0.5))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _copyCode,
                    icon: Icon(
                        _codeCopied ? Icons.check : Icons.copy, size: 18),
                    label: Text(_codeCopied ? 'Copied!' : 'Copy Code'),
                  ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.push(
                      '/reset-password',
                      extra: _phoneNumber,
                    ),
                    child: const Text('Continue to Reset Password'),
                  ),
                ],

                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('Back to Login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
