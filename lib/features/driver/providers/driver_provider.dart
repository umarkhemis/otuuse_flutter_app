import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../auth/providers/auth_provider.dart';
import '../data/driver_models.dart';
import '../data/driver_repository.dart';

class DriverState {
  const DriverState({
    this.isOnline = false,
    this.isTogglingAvailability = false,
    this.activeRide,
    this.isPerformingAction = false,
    this.errorMessage,
    this.completedRideId,
    this.locationError,
  });

  final bool isOnline;
  final bool isTogglingAvailability;
  final ActiveRide? activeRide;
  final bool isPerformingAction;
  final String? errorMessage;
  final String? completedRideId;

  /// Set if GPS permission was denied - shown to driver so they know why.
  final String? locationError;

  DriverState copyWith({
    bool? isOnline,
    bool? isTogglingAvailability,
    ActiveRide? activeRide,
    bool clearActiveRide = false,
    bool? isPerformingAction,
    String? errorMessage,
    bool clearError = false,
    String? completedRideId,
    bool clearCompletedRide = false,
    String? locationError,
    bool clearLocationError = false,
  }) {
    return DriverState(
      isOnline: isOnline ?? this.isOnline,
      isTogglingAvailability:
          isTogglingAvailability ?? this.isTogglingAvailability,
      activeRide: clearActiveRide ? null : (activeRide ?? this.activeRide),
      isPerformingAction: isPerformingAction ?? this.isPerformingAction,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      completedRideId: clearCompletedRide
          ? null
          : (completedRideId ?? this.completedRideId),
      locationError: clearLocationError
          ? null
          : (locationError ?? this.locationError),
    );
  }
}

class DriverNotifier extends Notifier<DriverState> {
  Timer? _pollTimer;
  Timer? _locationTimer;

  @override
  DriverState build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _locationTimer?.cancel();
    });
    return const DriverState();
  }

  DriverRepository get _repo =>
      DriverRepository(ref.read(apiClientProvider));

  // ── Availability ──────────────────────────────────────────────────────────

  Future<void> toggleAvailability() async {
    if (state.isTogglingAvailability) return;
    final goingOnline = !state.isOnline;
    state = state.copyWith(isTogglingAvailability: true, clearError: true);
    try {
      await _repo.setAvailability(goingOnline);
      state = state.copyWith(
        isOnline: goingOnline,
        isTogglingAvailability: false,
        clearActiveRide: !goingOnline,
        clearLocationError: true,
      );
      if (goingOnline) {
        _startPolling();
        await _startLocationTracking();
      } else {
        _stopPolling();
        _stopLocationTracking();
      }
    } catch (e) {
      state = state.copyWith(
        isTogglingAvailability: false,
        errorMessage: e.toString(),
      );
    }
  }

  // ── GPS location tracking ─────────────────────────────────────────────────

  Future<void> _startLocationTracking() async {
    // Check / request permission
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      final msg = permission == LocationPermission.deniedForever
          ? 'Location permission permanently denied. '
            'Enable it in your device settings to improve dispatch accuracy.'
          : 'Location permission denied. '
            'Your location won\'t be sent to passengers.';
      state = state.copyWith(locationError: msg);
      // Don't go offline - driver can still work, just without GPS
      return;
    }

    // Send current position immediately so dispatch can find the driver right away
    await _sendCurrentLocation();

    // Then refresh every 30 seconds while online
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _sendCurrentLocation(),
    );
  }

  Future<void> _sendCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      await _repo.updateLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        // position.speed is m/s; convert to km/h, clamp negatives to 0
        speedKmh: (position.speed * 3.6).clamp(0.0, 300.0),
        accuracyMeters: position.accuracy,
      );
    } catch (_) {
      // Silent - a missed update doesn't break anything
    }
  }

  void _stopLocationTracking() {
    _locationTimer?.cancel();
    _locationTimer = null;
  }

  // ── Ride polling ──────────────────────────────────────────────────────────

  void _startPolling() {
    _pollTimer?.cancel();
    _fetchActiveRide();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _fetchActiveRide(),
    );
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _fetchActiveRide() async {
    try {
      final ride = await _repo.getActiveRide();
      state = state.copyWith(
        activeRide: ride,
        clearActiveRide: ride == null,
      );
    } catch (_) {}
  }

  // ── Ride actions ──────────────────────────────────────────────────────────

  Future<void> performAction(String action) async {
    final ride = state.activeRide;
    if (ride == null || state.isPerformingAction) return;

    final rideId = ride.id;
    state = state.copyWith(isPerformingAction: true, clearError: true);

    try {
      await _repo.performAction(rideId, action);
      await _fetchActiveRide();
      state = state.copyWith(isPerformingAction: false);

      if (action == 'complete') {
        state = state.copyWith(completedRideId: rideId);
      }
    } catch (e) {
      state = state.copyWith(
        isPerformingAction: false,
        errorMessage: e.toString(),
      );
    }
  }

  void clearCompletedRide() =>
      state = state.copyWith(clearCompletedRide: true);
}

final driverProvider =
    NotifierProvider<DriverNotifier, DriverState>(DriverNotifier.new);
