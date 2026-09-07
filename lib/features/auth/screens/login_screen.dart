import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';

import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  String? _phoneNumber;
  String _role = 'passenger';
  bool _isRegister = false; // passenger can toggle login/register
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  bool get _isDriver => _role == 'driver';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_phoneNumber == null) {
      setState(() => _errorMessage = 'Enter your phone number');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() { _isLoading = true; _errorMessage = null; });

    try {
      if (_isDriver) {
        // Driver: always login
        await ref.read(authProvider.notifier).login(
          phoneNumber: _phoneNumber!,
          password: _passwordCtrl.text,
        );
      } else if (_isRegister) {
        // Passenger: register
        await ref.read(authProvider.notifier).register(
          phoneNumber: _phoneNumber!,
          name: _nameCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      } else {
        // Passenger: login
        await ref.read(authProvider.notifier).login(
          phoneNumber: _phoneNumber!,
          password: _passwordCtrl.text,
        );
      }
      // Router handles navigation based on role + mustChangePassword
    } catch (e) {
      setState(() => _errorMessage = _humaniseError(e.toString()));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _humaniseError(String raw) {
    if (raw.contains('already exists')) return 'An account with this number already exists. Please log in.';
    if (raw.contains('No account')) return 'No account found with this number. Please sign up.';
    if (raw.contains('Incorrect password')) return 'Incorrect password. Please try again.';
    if (raw.contains('suspended')) return 'Your account has been suspended. Contact the administrator.';
    if (raw.contains('password system')) return 'Please contact the administrator to reset your access.';
    return raw.replaceAll('Exception: ', '').replaceAll('ApiException: ', '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo / title
                    const Icon(Icons.directions_bike, size: 56, color: Color(0xFF2D6A4F)),
                    const SizedBox(height: 8),
                    const Text(
                      'Otuuse Transport',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isDriver ? 'Driver login' : (_isRegister ? 'Create account' : 'Welcome back'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),

                    // Role selector
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'passenger', label: Text('Passenger')),
                        ButtonSegment(value: 'driver', label: Text('Driver')),
                      ],
                      selected: {_role},
                      onSelectionChanged: (s) => setState(() {
                        _role = s.first;
                        _isRegister = false;
                        _errorMessage = null;
                      }),
                    ),
                    const SizedBox(height: 20),

                    // Driver info banner
                    if (_isDriver)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Use your registered phone number and the password set by your administrator.',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Name field (passenger register only)
                    if (!_isDriver && _isRegister) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Phone field
                    IntlPhoneField(
                      initialCountryCode: 'UG',
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (phone) => _phoneNumber = phone.completeNumber,
                    ),
                    const SizedBox(height: 16),

                    // Password field
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: _isDriver ? 'Password' : 'Password',
                        helperText: _isDriver ? null : (_isRegister ? 'At least 6 characters' : null),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Enter your password';
                        if (_isRegister && v.length < 6) return 'At least 6 characters';
                        return null;
                      },
                    ),

                    // Confirm password (register only)
                    if (!_isDriver && _isRegister) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm password',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v != _passwordCtrl.text ? 'Passwords do not match' : null,
                      ),
                    ],

                    const SizedBox(height: 24),

                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade900)),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Submit button
                    FilledButton(
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(height: 20, width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isDriver
                              ? 'Log In'
                              : (_isRegister ? 'Create Account' : 'Log In')),
                    ),

                    // Forgot password link
                    if (!_isRegister)
                      TextButton(
                        onPressed: () => context.push('/forgot-password'),
                        child: const Text('Forgot password?'),
                      ),

                    // Toggle login/register for passengers only
                    if (!_isDriver) ...[
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => setState(() {
                          _isRegister = !_isRegister;
                          _errorMessage = null;
                        }),
                        child: Text(_isRegister
                            ? 'Already have an account? Log in'
                            : "Don't have an account? Sign up"),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
