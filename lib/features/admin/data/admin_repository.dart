import 'package:dio/dio.dart' as dio_pkg;
import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import 'admin_models.dart';

class AdminRepository {
  AdminRepository(this._apiClient);
  final ApiClient _apiClient;

  Future<DashboardStats> getDashboard() async {
    try {
      final r = await _apiClient.dio.get('/admin/dashboard');
      return DashboardStats.fromJson(r.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<DriverListItem>> listDrivers() async {
    try {
      final r = await _apiClient.dio
          .get('/admin/drivers', queryParameters: {'limit': 100});
      final list = r.data as List<dynamic>;
      return list
          .map((e) => DriverListItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<DeliveryListItem>> listDeliveries({String? statusFilter}) async {
    try {
      final r = await _apiClient.dio.get(
        '/admin/deliveries',
        queryParameters: {
          'limit': 50,
          if (statusFilter != null) 'status_filter': statusFilter,
        },
      );
      final list = r.data as List<dynamic>;
      return list
          .map((e) => DeliveryListItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> replyToDelivery(
    String deliveryId,
    String message,
    String? newStatus,
  ) async {
    try {
      await _apiClient.dio.post(
        '/admin/deliveries/$deliveryId/reply',
        data: {
          'message': message,
          if (newStatus != null) 'new_status': newStatus,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<OnboardResult> onboardDriver({
    required String phoneNumber,
    required String name,
    required String initialPin,
    required int subscriptionMonths,
    String? plateNumber,
  }) async {
    try {
      final r = await _apiClient.dio.post('/admin/drivers/onboard', data: {
        'phone_number': phoneNumber,
        'name': name,
        'initial_pin': initialPin,
        'subscription_months': subscriptionMonths,
        if (plateNumber != null && plateNumber.isNotEmpty)
          'plate_number': plateNumber,
      });
      return OnboardResult.fromJson(r.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> suspendDriver(String driverId) async {
    try {
      await _apiClient.dio.patch('/admin/drivers/$driverId/suspend');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> reinstateDriver(String driverId) async {
    try {
      await _apiClient.dio.patch('/admin/drivers/$driverId/reinstate');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> renewSubscription(String driverId, int months) async {
    try {
      await _apiClient.dio.post(
        '/admin/drivers/$driverId/renew-subscription',
        queryParameters: {'months': months},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> uploadDeliveryPhoto(
    String deliveryId,
    List<int> bytes,
    String filename,
  ) async {
    try {
      final formData = dio_pkg.FormData.fromMap({
        'file': dio_pkg.MultipartFile.fromBytes(bytes, filename: filename),
      });
      await _apiClient.dio.post(
        '/admin/deliveries/$deliveryId/photo',
        data: formData,
        options: dio_pkg.Options(contentType: 'multipart/form-data'),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Rides, driver documents, strikes, wallet and audit log
  // ---------------------------------------------------------------------------

  Future<List<AdminRide>> listRides({String? status, int offset = 0}) async {
    try {
      final r = await _apiClient.dio.get(
        '/admin/rides',
        queryParameters: {
          if (status != null) 'status_filter': status,
          'limit': 50,
          'offset': offset,
        },
      );
      return (r.data as List)
          .map((e) => AdminRide.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<RideTrail> getRideTrail(String rideId) async {
    try {
      final r = await _apiClient.dio.get('/admin/rides/$rideId/trail');
      return RideTrail.fromJson(r.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<DriverDocuments> getDriverDocuments(String driverId) async {
    try {
      final r = await _apiClient.dio.get('/admin/drivers/$driverId/documents');
      return DriverDocuments.fromJson(r.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> verifyDriverDocuments(String driverId) async {
    try {
      await _apiClient.dio.patch('/admin/drivers/$driverId/verify-documents');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> uploadDriverDocument(
    String driverId,
    String docType,
    List<int> bytes,
    String filename,
  ) async {
    try {
      final formData = dio_pkg.FormData.fromMap({
        'doc_type': docType,
        'file': dio_pkg.MultipartFile.fromBytes(bytes, filename: filename),
      });
      await _apiClient.dio.post(
        '/admin/drivers/$driverId/upload-document',
        data: formData,
        options: dio_pkg.Options(contentType: 'multipart/form-data'),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> issueStrike(String driverId, String reason, String notes) async {
    try {
      await _apiClient.dio.post(
        '/admin/drivers/$driverId/strike',
        queryParameters: {
          'reason': reason,
          if (notes.isNotEmpty) 'notes': notes,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Downloads a stored document. Local-storage URLs point at the API and
  /// need the admin token; presigned (S3) URLs must be fetched without it.
  Future<List<int>> fetchDocumentBytes(String url) async {
    try {
      const marker = '/api/v1';
      final options = dio_pkg.Options(responseType: dio_pkg.ResponseType.bytes);
      final isOwnApi = url.contains('/admin/documents/');
      final r = isOwnApi
          ? await _apiClient.dio.get<List<int>>(
              url.substring(url.indexOf(marker) + marker.length),
              options: options,
            )
          : await dio_pkg.Dio().get<List<int>>(url, options: options);
      return r.data ?? const <int>[];
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<AdminWallet> getWallet() async {
    try {
      final r = await _apiClient.dio.get('/admin/wallet/balance');
      return AdminWallet.fromJson(r.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<String> withdraw(int amountUgx, String? phoneNumber) async {
    try {
      final r = await _apiClient.dio.post(
        '/admin/wallet/withdraw',
        data: {
          'amount_ugx': amountUgx,
          if (phoneNumber != null && phoneNumber.isNotEmpty)
            'phone_number': phoneNumber,
        },
      );
      final data = r.data;
      return data is Map && data['message'] is String
          ? data['message'] as String
          : 'Withdrawal requested';
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<AuditLogEntry>> getAuditLog({int offset = 0}) async {
    try {
      final r = await _apiClient.dio.get(
        '/admin/audit-log',
        queryParameters: {'limit': 50, 'offset': offset},
      );
      return (r.data as List)
          .map((e) => AuditLogEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
