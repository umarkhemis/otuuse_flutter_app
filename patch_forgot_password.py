"""
Apply all forgot-password Flutter wiring.
Run from WSL.
"""

BASE = "/mnt/c/Users/KAB-STUDENT/project/otuuse_flutter_app"

# ── 1. auth_repository.dart - add forgotPassword + resetPassword ──────────────
repo_path = f"{BASE}/lib/features/auth/data/auth_repository.dart"
with open(repo_path) as f:
    repo = f.read()

new_methods = '''
  /// Returns the 6-digit reset code shown to the user on-screen.
  Future<String> forgotPassword(String phoneNumber) async {
    try {
      final response = await _apiClient.dio.post('/auth/forgot-password', data: {
        'phone_number': phoneNumber,
      });
      return (response.data['code'] as String?) ?? '';
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> resetPassword({
    required String phoneNumber,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _apiClient.dio.post('/auth/reset-password', data: {
        'phone_number': phoneNumber,
        'code': code,
        'new_password': newPassword,
      });
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
'''

if 'forgotPassword' not in repo:
    repo = repo.rstrip().rstrip('}') + new_methods + '\n}\n'
    with open(repo_path, 'w') as f:
        f.write(repo)
    print("Done - auth_repository.dart: forgotPassword + resetPassword added")
else:
    print("SKIP - already present")

# ── 2. app_router.dart - add /forgot-password and /reset-password routes ─────
router_path = f"{BASE}/lib/core/router/app_router.dart"
with open(router_path) as f:
    router = f.read()

# Add imports
old_import = "import '../../features/auth/screens/change_password_screen.dart';"
new_import = (
    "import '../../features/auth/screens/change_password_screen.dart';\n"
    "import '../../features/auth/screens/forgot_password_screen.dart';\n"
    "import '../../features/auth/screens/reset_password_screen.dart';"
)
if old_import in router and 'forgot_password_screen' not in router:
    router = router.replace(old_import, new_import, 1)

# Add routes before the closing bracket
old_routes_end = """      GoRoute(
        path: '/driver-home',
        builder: (_, __) => const DriverHomeScreen(),
      ),
    ],
  );
});"""

new_routes_end = """      GoRoute(
        path: '/driver-home',
        builder: (_, __) => const DriverHomeScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => ResetPasswordScreen(
          phoneNumber: state.extra as String?,
        ),
      ),
    ],
  );
});"""

if old_routes_end in router:
    router = router.replace(old_routes_end, new_routes_end, 1)
    print("Done - app_router.dart: forgot/reset routes added")
else:
    print("WARNING: router routes anchor not found")

with open(router_path, 'w') as f:
    f.write(router)

# ── 3. login_screen.dart - add "Forgot password?" link ───────────────────────
login_path = f"{BASE}/lib/features/auth/screens/login_screen.dart"
with open(login_path) as f:
    login = f.read()

# Add GoRouter import if not there
if "go_router" not in login:
    login = login.replace(
        "import 'package:flutter_riverpod/flutter_riverpod.dart';",
        "import 'package:flutter_riverpod/flutter_riverpod.dart';\nimport 'package:go_router/go_router.dart';"
    )

# Add forgot link after the submit button, before the register toggle
old_submit_area = """                    // Toggle login/register for passengers only
                    if (!_isDriver) ...["""

new_submit_area = """                    // Forgot password link
                    if (!_isRegister)
                      TextButton(
                        onPressed: () => context.push('/forgot-password'),
                        child: const Text('Forgot password?'),
                      ),

                    // Toggle login/register for passengers only
                    if (!_isDriver) ...["""

if old_submit_area in login:
    login = login.replace(old_submit_area, new_submit_area, 1)
    with open(login_path, 'w') as f:
        f.write(login)
    print("Done - login_screen.dart: Forgot password link added")
else:
    print("WARNING: login_screen anchor not found")

print("\nAll forgot-password patches done.")
