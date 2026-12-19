class DashboardStats {
  const DashboardStats({
    required this.driversOnlineNow,
    required this.totalActiveDrivers,
    required this.activeRidesNow,
    required this.ridesCompletedToday,
    required this.revenueToday,
    required this.pendingDeliveries,
  });

  final int driversOnlineNow;
  final int totalActiveDrivers;
  final int activeRidesNow;
  final int ridesCompletedToday;
  final int revenueToday;
  final int pendingDeliveries;

  factory DashboardStats.fromJson(Map<String, dynamic> json) => DashboardStats(
        driversOnlineNow: json['drivers_online_now'] as int,
        totalActiveDrivers: json['total_active_drivers'] as int,
        activeRidesNow: json['active_rides_now'] as int,
        ridesCompletedToday: json['rides_completed_today'] as int,
        revenueToday: json['revenue_today_ugx'] as int,
        pendingDeliveries: json['pending_delivery_requests'] as int,
      );
}

class DriverListItem {
  const DriverListItem({
    required this.userId,
    required this.name,
    required this.phoneNumber,
    required this.isActive,
    required this.availability,
    required this.rating,
    required this.totalRides,
    required this.subscriptionActive,
    this.subscriptionExpiresAt,
    required this.documentsVerified,
    required this.walletBalanceUgx,
    this.plateNumber,
  });

  final String userId;
  final String name;
  final String phoneNumber;
  final bool isActive;
  final String availability;
  final double rating;
  final int totalRides;
  final bool subscriptionActive;
  final String? subscriptionExpiresAt;
  final bool documentsVerified;
  final int walletBalanceUgx;
  final String? plateNumber;

  factory DriverListItem.fromJson(Map<String, dynamic> json) => DriverListItem(
        userId: json['user_id'] as String,
        name: json['name'] as String,
        phoneNumber: json['phone_number'] as String,
        isActive: json['is_active'] as bool,
        availability: json['availability'] as String,
        rating: (json['rating'] as num).toDouble(),
        totalRides: json['total_rides'] as int,
        subscriptionActive: json['subscription_active'] as bool,
        subscriptionExpiresAt: json['subscription_expires_at'] as String?,
        documentsVerified: json['documents_verified'] as bool,
        walletBalanceUgx: json['wallet_balance_ugx'] as int,
        plateNumber: json['plate_number'] as String?,
      );
}

class DeliveryListItem {
  const DeliveryListItem({
    required this.id,
    required this.passengerId,
    required this.passengerName,
    required this.passengerPhone,
    required this.pickupName,
    required this.dropoffName,
    required this.itemDescription,
    required this.isUrgent,
    required this.status,
    required this.createdAt,
    this.agreedFareUgx,
    this.adminNotes,
  });

  final String id;
  final String passengerId;
  final String passengerName;
  final String passengerPhone;
  final String pickupName;
  final String dropoffName;
  final String itemDescription;
  final bool isUrgent;
  final String status;
  final String createdAt;
  final int? agreedFareUgx;
  final String? adminNotes;

  factory DeliveryListItem.fromJson(Map<String, dynamic> json) => DeliveryListItem(
        id: json['id'] as String,
        passengerId: json['passenger_id'] as String,
        passengerName: json['passenger_name'] as String? ?? 'Unknown',
        passengerPhone: json['passenger_phone'] as String? ?? '',
        pickupName: json['pickup_name'] as String,
        dropoffName: json['dropoff_name'] as String,
        itemDescription: json['item_description'] as String,
        isUrgent: json['is_urgent'] as bool? ?? false,
        status: json['status'] as String,
        createdAt: json['created_at'] as String,
        agreedFareUgx: json['agreed_fare_ugx'] as int?,
        adminNotes: json['admin_notes'] as String?,
      );
}

class OnboardResult {
  const OnboardResult({
    required this.driverId,
    required this.phoneNumber,
    required this.inviteCode,
    required this.message,
  });

  final String driverId;
  final String phoneNumber;
  final String inviteCode;
  final String message;

  factory OnboardResult.fromJson(Map<String, dynamic> json) => OnboardResult(
        driverId: json['driver_id'] as String,
        phoneNumber: json['phone_number'] as String,
        inviteCode: json['invite_code'] as String,
        message: json['message'] as String,
      );
}

// -----------------------------------------------------------------------------
// RIDES, DOCUMENTS, WALLET AND AUDIT LOG
// -----------------------------------------------------------------------------

class AdminRide {
  const AdminRide({
    required this.id,
    required this.pickupName,
    required this.dropoffName,
    required this.status,
    required this.requestedAt,
    this.driverId,
    this.estimatedFareUgx,
    this.finalFareUgx,
    this.commissionUgx,
    this.completedAt,
  });

  final String id;
  final String pickupName;
  final String dropoffName;
  final String status;
  final String requestedAt;
  final String? driverId;
  final int? estimatedFareUgx;
  final int? finalFareUgx;
  final int? commissionUgx;
  final String? completedAt;

  factory AdminRide.fromJson(Map<String, dynamic> json) => AdminRide(
        id: json['id'] as String,
        pickupName: json['pickup_name'] as String? ?? '',
        dropoffName: json['dropoff_name'] as String? ?? '',
        status: json['status'] as String,
        requestedAt: json['requested_at'] as String? ?? '',
        driverId: json['driver_id'] as String?,
        estimatedFareUgx: (json['estimated_fare_ugx'] as num?)?.toInt(),
        finalFareUgx: (json['final_fare_ugx'] as num?)?.toInt(),
        commissionUgx: (json['commission_ugx'] as num?)?.toInt(),
        completedAt: json['completed_at'] as String?,
      );
}

class RideTrailPoint {
  const RideTrailPoint({
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
    this.speedKmh,
    this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final String recordedAt;
  final double? speedKmh;
  final double? accuracyMeters;

  factory RideTrailPoint.fromJson(Map<String, dynamic> json) => RideTrailPoint(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        recordedAt: json['recorded_at'] as String? ?? '',
        speedKmh: (json['speed_kmh'] as num?)?.toDouble(),
        accuracyMeters: (json['accuracy_meters'] as num?)?.toDouble(),
      );
}

class RideTrail {
  const RideTrail({required this.pointCount, required this.points});

  final int pointCount;
  final List<RideTrailPoint> points;

  factory RideTrail.fromJson(Map<String, dynamic> json) => RideTrail(
        pointCount: (json['point_count'] as num?)?.toInt() ?? 0,
        points: ((json['trail'] as List?) ?? const [])
            .map((e) => RideTrailPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class DriverDocuments {
  const DriverDocuments({
    required this.isVerified,
    this.nationalIdUrl,
    this.licenseUrl,
    this.registrationUrl,
  });

  final bool isVerified;
  final String? nationalIdUrl;
  final String? licenseUrl;
  final String? registrationUrl;

  bool get allUploaded =>
      nationalIdUrl != null && licenseUrl != null && registrationUrl != null;

  factory DriverDocuments.fromJson(Map<String, dynamic> json) =>
      DriverDocuments(
        isVerified: json['is_documents_verified'] as bool? ?? false,
        nationalIdUrl: json['national_id_url'] as String?,
        licenseUrl: json['license_url'] as String?,
        registrationUrl: json['registration_url'] as String?,
      );
}

class AdminWallet {
  const AdminWallet({
    required this.walletBalanceUgx,
    required this.totalCommissionsReceivedUgx,
    required this.totalWithdrawnUgx,
  });

  final int walletBalanceUgx;
  final int totalCommissionsReceivedUgx;
  final int totalWithdrawnUgx;

  factory AdminWallet.fromJson(Map<String, dynamic> json) => AdminWallet(
        walletBalanceUgx: (json['wallet_balance_ugx'] as num?)?.toInt() ?? 0,
        totalCommissionsReceivedUgx:
            (json['total_commissions_received_ugx'] as num?)?.toInt() ?? 0,
        totalWithdrawnUgx:
            (json['total_withdrawn_ugx'] as num?)?.toInt() ?? 0,
      );
}

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.adminName,
    required this.action,
    required this.createdAt,
    this.targetType,
    this.targetId,
    this.details,
  });

  final String id;
  final String adminName;
  final String action;
  final String createdAt;
  final String? targetType;
  final String? targetId;
  final String? details;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) => AuditLogEntry(
        id: json['id'] as String,
        adminName: json['admin_name'] as String? ?? '',
        action: json['action'] as String? ?? '',
        createdAt: json['created_at'] as String? ?? '',
        targetType: json['target_type'] as String?,
        targetId: json['target_id'] as String?,
        details: json['details'] as String?,
      );
}
