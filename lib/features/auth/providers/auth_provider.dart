import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/push/push_service.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_repository.dart';
import '../data/auth_session.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState({this.status = AuthStatus.unknown, this.session});
  final AuthStatus status;
  final AuthSession? session;
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthState();
  }

  Future<void> _restore() async {
    final session = await ref.read(authRepositoryProvider).restoreSession();
    state = AuthState(
      status: session != null ? AuthStatus.authenticated : AuthStatus.unauthenticated,
      session: session,
    );
    if (session != null) _registerPush();
  }

  void _registerPush() {
    unawaited(PushService.instance.registerDevice(ref.read(apiClientProvider)));
  }

  Future<void> register({
    required String phoneNumber,
    required String name,
    required String password,
  }) async {
    final session = await ref.read(authRepositoryProvider).register(
          phoneNumber: phoneNumber,
          name: name,
          password: password,
        );
    state = AuthState(status: AuthStatus.authenticated, session: session);
    _registerPush();
  }

  Future<void> login({
    required String phoneNumber,
    required String password,
  }) async {
    final session = await ref.read(authRepositoryProvider).login(
          phoneNumber: phoneNumber,
          password: password,
        );
    state = AuthState(status: AuthStatus.authenticated, session: session);
    _registerPush();
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await ref.read(authRepositoryProvider).changePassword(
          oldPassword: oldPassword,
          newPassword: newPassword,
        );
    // Update session to clear mustChangePassword
    if (state.session != null) {
      state = AuthState(
        status: AuthStatus.authenticated,
        session: AuthSession(
          userId: state.session!.userId,
          role: state.session!.role,
          name: state.session!.name,
          mustChangePassword: false,
          isSuperAdmin: state.session!.isSuperAdmin,
        ),
      );
    }
  }

  Future<void> logout() async {
    await ref
        .read(authRepositoryProvider)
        .logout(fcmToken: PushService.instance.token);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => const TokenStorage());

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  return ApiClient(
    storage,
    onAuthFailure: () => ref.read(authProvider.notifier).logout(),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  );
});

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
