"""
Adds wallet top-up and withdraw to driver repository + wallet balance to driver state.
Run from WSL.
"""

BASE = "/mnt/c/Users/KAB-STUDENT/project/otuuse_flutter_app"

# ── driver_repository.dart - add wallet methods ───────────────────────────────
repo_path = f"{BASE}/lib/features/driver/data/driver_repository.dart"
with open(repo_path) as f:
    repo = f.read()

wallet_methods = '''
  Future<Map<String, dynamic>> initiatWalletTopup(int amountUgx) async {
    try {
      final response = await _apiClient.dio.post(
        '/driver/wallet/topup',
        data: {'amount_ugx': amountUgx},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> withdrawFromWallet(int amountUgx, String? phoneNumber) async {
    try {
      await _apiClient.dio.post('/driver/wallet/withdraw', data: {
        'amount_ugx': amountUgx,
        if (phoneNumber != null && phoneNumber.isNotEmpty) 'phone_number': phoneNumber,
      });
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<int> getWalletBalance() async {
    try {
      final response = await _apiClient.dio.get('/driver/earnings');
      final data = response.data as Map<String, dynamic>;
      return data['wallet_balance_ugx'] as int? ?? 0;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
'''

if 'initiatWalletTopup' not in repo:
    repo = repo.rstrip().rstrip('}') + wallet_methods + '\n}\n'
    with open(repo_path, 'w') as f:
        f.write(repo)
    print("Done - driver_repository.dart: wallet methods added")
else:
    print("SKIP - wallet methods already present")

# ── driver_provider.dart - add walletBalanceUgx to DriverState ───────────────
provider_path = f"{BASE}/lib/features/driver/providers/driver_provider.dart"
with open(provider_path) as f:
    provider = f.read()

# Add walletBalanceUgx to DriverState constructor
old_constructor = """  const DriverState({
    this.isOnline = false,
    this.isTogglingAvailability = false,
    this.activeRide,
    this.isPerformingAction = false,
    this.errorMessage,
    this.completedRideId,
    this.locationError,
  });"""

new_constructor = """  const DriverState({
    this.isOnline = false,
    this.isTogglingAvailability = false,
    this.activeRide,
    this.isPerformingAction = false,
    this.errorMessage,
    this.completedRideId,
    this.locationError,
    this.walletBalanceUgx = 0,
  });"""

if old_constructor in provider:
    provider = provider.replace(old_constructor, new_constructor, 1)

# Add walletBalanceUgx field
old_field = "  final String? locationError;"
new_field = "  final String? locationError;\n  final int walletBalanceUgx;"
if old_field in provider and 'walletBalanceUgx' not in provider:
    provider = provider.replace(old_field, new_field, 1)

# Add to copyWith
old_copywith_return = """      locationError: clearLocationError
          ? null
          : (locationError ?? this.locationError),
    );"""

new_copywith_return = """      locationError: clearLocationError
          ? null
          : (locationError ?? this.locationError),
      walletBalanceUgx: walletBalanceUgx ?? this.walletBalanceUgx,
    );"""

if old_copywith_return in provider:
    provider = provider.replace(old_copywith_return, new_copywith_return, 1)

# Add walletBalanceUgx param to copyWith signature
old_copywith_sig = "    bool clearLocationError = false,"
new_copywith_sig = "    bool clearLocationError = false,\n    int? walletBalanceUgx,"
if old_copywith_sig in provider:
    provider = provider.replace(old_copywith_sig, new_copywith_sig, 1)

# Fetch wallet balance when going online
old_start_polling = """      if (goingOnline) {
        _startPolling();
        await _startLocationTracking();"""

new_start_polling = """      if (goingOnline) {
        _startPolling();
        await _startLocationTracking();
        _fetchWalletBalance();"""

if old_start_polling in provider:
    provider = provider.replace(old_start_polling, new_start_polling, 1)

# Add _fetchWalletBalance method
wallet_method = """
  Future<void> _fetchWalletBalance() async {
    try {
      final balance = await _repo.getWalletBalance();
      state = state.copyWith(walletBalanceUgx: balance);
    } catch (_) {}
  }

"""

if '_fetchWalletBalance' not in provider:
    provider = provider.replace(
        '  void _startPolling() {',
        wallet_method + '  void _startPolling() {'
    )

with open(provider_path, 'w') as f:
    f.write(provider)
print("Done - driver_provider.dart: walletBalanceUgx added to state")
