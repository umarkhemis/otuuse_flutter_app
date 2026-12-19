import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/screens/admin_home_screen.dart';
import '../../features/auth/data/auth_session.dart';
import '../../features/auth/data/auth_session.dart';
import '../../features/admin_auth/screens/admin_login_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/change_password_screen.dart';

final adminRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final status = authState.status;
      final session = authState.session;
      final loc = state.matchedLocation;

      if (status == AuthStatus.unknown) return null;

      if (status == AuthStatus.unauthenticated) {
        return loc == '/admin-login' ? null : '/admin-login';
      }

      // Logged in but not admin - back to login
      if (session == null || session.role != UserRole.admin) {
        return '/admin-login';
      }

      // New admins must replace their temporary password first
      if (session.mustChangePassword && loc != '/change-password') {
        return '/change-password';
      }

      if (loc == '/admin-login' || loc == '/' || loc == '/change-password') {
        return '/admin-home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/admin-login',
        builder: (_, __) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/admin-home',
        builder: (_, __) => const AdminHomeScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (_, __) => const ChangePasswordScreen(),
      ),
    ],
  );
});

