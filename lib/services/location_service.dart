import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LocationService {
  StreamSubscription<Position>? _positionStream;

  // ─── Permission ──────────────────────────────────────────────────

  Future<bool> requestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  // ─── One-time Location ───────────────────────────────────────────

  Future<Position?> getCurrentPosition() async {
    final hasPermission = await requestPermission();
    if (!hasPermission) return null;

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 10),
    );
  }

  Future<GeoPoint?> getCurrentGeoPoint() async {
    final position = await getCurrentPosition();
    if (position == null) return null;
    return GeoPoint(position.latitude, position.longitude);
  }

  // ─── Reverse Geocoding ───────────────────────────────────────────

  Future<String?> getAddressFromPosition(Position position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        return '${place.street}, ${place.locality}, ${place.administrativeArea}';
      }
    } catch (e) {
      // ignore geocoding errors, location is still captured
    }
    return null;
  }

  // ─── Live Tracking ───────────────────────────────────────────────

  void startLiveTracking({
    required Function(Position) onLocationUpdate,
    int intervalSeconds = 5,
  }) {
    final settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10, // update every 10 meters
    );

    _positionStream = Geolocator.getPositionStream(locationSettings: settings)
        .listen(onLocationUpdate);
  }

  void stopLiveTracking() {
    _positionStream?.cancel();
    _positionStream = null;
  }

  // ─── Distance ────────────────────────────────────────────────────

  double distanceBetween({
    required double startLat,
    required double startLon,
    required double endLat,
    required double endLon,
  }) {
    return Geolocator.distanceBetween(startLat, startLon, endLat, endLon) / 1000;
    // returns kilometers
  }
}
