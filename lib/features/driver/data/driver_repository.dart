

import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../data/driver_models.dart';

class DriverRepository {
  DriverRepository(this._apiClient);

  final ApiClient _apiClient;

  // ---------------------------------------------------------------------------
  // DRIVER AVAILABILITY
  // ---------------------------------------------------------------------------

  Future<void> setAvailability(bool online) async {
    try {
      await _apiClient.dio.post(
        '/driver/availability',
        data: {'online': online},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // ACTIVE RIDE
  // ---------------------------------------------------------------------------

  Future<ActiveRide?> getActiveRide() async {
    try {
      final response = await _apiClient.dio.get(
        '/driver/ride/active',
      );

      final data = response.data as Map<String, dynamic>;
      final ride = data['ride'];

      if (ride == null) return null;

      return ActiveRide.fromJson(
        ride as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // DRIVER LOCATION
  // ---------------------------------------------------------------------------

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double speedKmh = 0.0,
    double accuracyMeters = 10.0,
  }) async {
    try {
      await _apiClient.dio.post(
        '/driver/location',
        data: {
          'latitude': latitude,
          'longitude': longitude,
          'speed_kmh': speedKmh.clamp(0.0, 300.0),
          'accuracy_meters': accuracyMeters.clamp(0.0, 9999.0),
          'recorded_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
    } on DioException {
      // Location updates are best-effort.
      // A missed update should not interrupt the driver experience.
    }
  }

  // ---------------------------------------------------------------------------
  // RIDE ACTIONS
  // ---------------------------------------------------------------------------

  /// Supported actions:
  /// accept, decline, arrived, start, complete
  Future<void> performAction(
    String rideId,
    String action,
  ) async {
    try {
      await _apiClient.dio.post(
        '/driver/ride/$rideId/action',
        data: {'action': action},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // WALLET TOP-UP - MARZPAY
  // ---------------------------------------------------------------------------

  /// Initiates a driver wallet top-up through MarzPay.
  ///
  /// Backend:
  /// POST /api/v1/driver/wallet/topup
  ///
  /// Returns:
  /// status, reference, transaction_uuid, amount_ugx,
  /// phone_number and message.
  ///
  /// The transaction initially remains pending until
  /// MarzPay confirms payment through the backend.
  Future<Map<String, dynamic>> initiatWalletTopup(
    int amountUgx, {
    String? phoneNumber,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/driver/wallet/topup',
        data: {
          'amount_ugx': amountUgx,
          if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
            'phone_number': phoneNumber.trim(),
        },
      );

      return Map<String, dynamic>.from(
        response.data as Map,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // Correctly spelled alias for future callers.
  Future<Map<String, dynamic>> initiateWalletTopup(
    int amountUgx, {
    String? phoneNumber,
  }) {
    return initiatWalletTopup(
      amountUgx,
      phoneNumber: phoneNumber,
    );
  }

  // ---------------------------------------------------------------------------
  // WALLET WITHDRAWAL - MARZPAY
  // ---------------------------------------------------------------------------

  /// Initiates a driver withdrawal through MarzPay.
  ///
  /// Backend:
  /// POST /api/v1/driver/wallet/withdraw
  ///
  /// Returns:
  /// status, reference, transaction_uuid, amount_ugx,
  /// new_balance_ugx and message.
  ///
  /// A successful request means the withdrawal was submitted,
  /// not necessarily completed.
  Future<Map<String, dynamic>> withdrawFromWallet(
    int amountUgx,
    String? phoneNumber,
  ) async {
    try {
      final response = await _apiClient.dio.post(
        '/driver/wallet/withdraw',
        data: {
          'amount_ugx': amountUgx,
          if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
            'phone_number': phoneNumber.trim(),
        },
      );

      return Map<String, dynamic>.from(
        response.data as Map,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // WALLET BALANCE AND EARNINGS
  // ---------------------------------------------------------------------------

  /// Backend:
  /// GET /api/v1/driver/earnings
  Future<int> getWalletBalance() async {
    try {
      final response = await _apiClient.dio.get(
        '/driver/earnings',
      );

      final data = response.data as Map<String, dynamic>;

      final balance = data['wallet_balance_ugx'];

      if (balance is num) {
        return balance.toInt();
      }

      return 0;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Retrieves total completed driver earnings.
  Future<int> getTotalEarnings() async {
    try {
      final response = await _apiClient.dio.get(
        '/driver/earnings',
      );

      final data = response.data as Map<String, dynamic>;
      final earnings = data['total_earnings_ugx'];

      if (earnings is num) {
        return earnings.toInt();
      }

      return 0;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Uploads one verification document (national_id, license, registration).
  Future<void> uploadDocument(
    String docType,
    List<int> bytes,
    String filename,
  ) async {
    try {
      final formData = FormData.fromMap({
        'doc_type': docType,
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      await _apiClient.dio.post(
        '/driver/documents',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
