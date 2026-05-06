import 'package:flutter/foundation.dart';
import '../services/location_service.dart';
import 'package:geolocator/geolocator.dart';

class LocationProvider extends ChangeNotifier {
  final LocationService _locationService = LocationService();
  Position? _currentPosition;
  bool _isTracking = false;

  Position? get currentPosition => _currentPosition;
  bool get isTracking => _isTracking;

  double? get latitude => _currentPosition?.latitude;
  double? get longitude => _currentPosition?.longitude;

  Future<void> fetchCurrentLocation() async {
    final position = await _locationService.getCurrentPosition();
    if (position != null) {
      _currentPosition = position;
      notifyListeners();
    }
  }

  void startTracking({required Function(Position) onUpdate}) {
    _isTracking = true;
    notifyListeners();
    _locationService.startLiveTracking(
      onLocationUpdate: (position) {
        _currentPosition = position;
        notifyListeners();
        onUpdate(position);
      },
    );
  }

  void stopTracking() {
    _isTracking = false;
    _locationService.stopLiveTracking();
    notifyListeners();
  }
}
