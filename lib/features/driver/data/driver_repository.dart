import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../data/driver_models.dart';

class DriverRepository {
  DriverRepository(this._apiClient);
  final ApiClient _apiClient;

  Future<void> setAvailability(bool online) async {
    try {
      await _apiClient.dio.post('/driver/availability', data: {'online': online});
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<ActiveRide?> getActiveRide() async {
    try {
      final response = await _apiClient.dio.get('/driver/ride/active');
      final data = response.data as Map<String, dynamic>;
      final ride = data['ride'];
      if (ride == null) return null;
      return ActiveRide.fromJson(ride as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Sends driver GPS position to the backend.
  /// Called immediately on going online, then every 30 seconds.
  /// Silent on failure - location updates are best-effort.
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double speedKmh = 0.0,
    double accuracyMeters = 10.0,
  }) async {
    try {
      await _apiClient.dio.post('/driver/location', data: {
        'latitude': latitude,
        'longitude': longitude,
        'speed_kmh': speedKmh.clamp(0.0, 300.0),
        'accuracy_meters': accuracyMeters.clamp(0.0, 9999.0),
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on DioException catch (_) {
      // Silent - a missed location update is not fatal
    }
  }

  /// action: accept | decline | arrived | start | complete
  Future<void> performAction(String rideId, String action) async {
    try {
      await _apiClient.dio.post(
        '/driver/ride/$rideId/action',
        data: {'action': action},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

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

}
