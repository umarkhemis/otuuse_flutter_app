
import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import 'wallet_models.dart';

class WalletRepository {
  WalletRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<int> getBalance() async {
    try {
      final response = await _apiClient.dio.get('/payments/wallet/balance');
      return (response.data as Map<String, dynamic>)['balance_ugx'] as int;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Initiates a MarzPay USSD push prompt to MTN MoMo or Airtel Money.
  Future<String> initiateTopup(int amountUgx, {String? phoneNumber}) async {
    try {
      final payload = <String, dynamic>{
        'amount_ugx': amountUgx,
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
          'phone_number': phoneNumber.trim(),
      };
      final response = await _apiClient.dio.post(
        '/payments/topup/initiate',
        data: payload,
      );
      final data = response.data as Map<String, dynamic>;
      return (data['message'] as String?) ??
          'Approve the Mobile Money PIN prompt on your phone to complete top-up.';
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Driver withdraws wallet earnings directly to MTN MoMo or Airtel Money.
  Future<Map<String, dynamic>> initiateWithdrawal(
    int amountUgx, {
    String? phoneNumber,
  }) async {
    try {
      final payload = <String, dynamic>{
        'amount_ugx': amountUgx,
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
          'phone_number': phoneNumber.trim(),
      };
      final response = await _apiClient.dio.post(
        '/payments/withdraw',
        data: payload,
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<WalletTransaction>> getTransactions() async {
    try {
      final response = await _apiClient.dio.get('/payments/transactions');
      final list = response.data as List<dynamic>;
      return list
          .map((e) =>
              WalletTransaction.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
