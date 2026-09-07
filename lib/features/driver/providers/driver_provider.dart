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
    this.walletBalanceUgx = 0,
  });

  final bool isOnline;
  final bool isTogglingAvailability;
  final ActiveRide? activeRide;
  final bool isPerformingAction;
  final String? errorMessage;
  final String? completedRideId;
  final String? locationError;
  final int walletBalanceUgx;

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
    int? walletBalanceUgx,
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
      walletBalanceUgx: walletBalanceUgx ?? this.walletBalanceUgx,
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
    // Fetch wallet balance on load
    Future.microtask(_fetchWalletBalance);
    return const DriverState();
  }

  DriverRepository get _repo =>
      DriverRepository(ref.read(apiClientProvider));

  Future<void> _fetchWalletBalance() async {
    try {
      final balance = await _repo.getWalletBalance();
      state = state.copyWith(walletBalanceUgx: balance);
    } catch (_) {}
  }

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
        await _fetchWalletBalance();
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

  Future<void> _startLocationTracking() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      state = state.copyWith(
        locationError: permission == LocationPermission.deniedForever
            ? 'Location permission permanently denied. Enable in settings.'
            : 'Location permission denied. Dispatch accuracy reduced.',
      );
      return;
    }
    await _sendCurrentLocation();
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
        speedKmh: (position.speed * 3.6).clamp(0.0, 300.0),
        accuracyMeters: position.accuracy,
      );
    } catch (_) {}
  }

  void _stopLocationTracking() {
    _locationTimer?.cancel();
    _locationTimer = null;
  }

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
        await _fetchWalletBalance(); // refresh after commission deducted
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
