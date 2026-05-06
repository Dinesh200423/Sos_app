import 'dart:math';
import '../constants/app_constants.dart';

class HaversineUtil {
  /// Calculate distance between two GPS coordinates in kilometers
  static double calculateDistance({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return AppConstants.earthRadiusKm * c;
  }

  static double _toRadians(double degree) => degree * (pi / 180);

  /// Check if a point is within a given radius
  static bool isWithinRadius({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
    required double radiusKm,
  }) {
    final distance = calculateDistance(
      lat1: lat1,
      lon1: lon1,
      lat2: lat2,
      lon2: lon2,
    );
    return distance <= radiusKm;
  }

  /// Calculate estimated time of arrival in minutes (assuming avg speed)
  static int estimateArrivalMinutes({
    required double distanceKm,
    double avgSpeedKmh = 40.0, // urban average
  }) {
    if (distanceKm <= 0) return 1;
    final timeHours = distanceKm / avgSpeedKmh;
    return (timeHours * 60).ceil();
  }

  /// Format distance for display
  static String formatDistance(double km) {
    if (km < 1.0) {
      return '${(km * 1000).toStringAsFixed(0)} m';
    }
    return '${km.toStringAsFixed(1)} km';
  }
}
