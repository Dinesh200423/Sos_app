import 'package:flutter/foundation.dart';
import '../models/emergency_model.dart';
import '../services/emergency_service.dart';

class EmergencyProvider extends ChangeNotifier {
  final EmergencyService _emergencyService = EmergencyService();

  EmergencyModel? _activeEmergency;
  List<EmergencyModel> _emergencyHistory = [];
  bool _isLoading = false;
  String? _error;

  EmergencyModel? get activeEmergency => _activeEmergency;
  List<EmergencyModel> get emergencyHistory => _emergencyHistory;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasActiveEmergency => _activeEmergency != null;

  void setActiveEmergency(EmergencyModel emergency) {
    _activeEmergency = emergency;
    notifyListeners();
  }

  void clearActiveEmergency() {
    _activeEmergency = null;
    notifyListeners();
  }

  void setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  void setError(String? msg) {
    _error = msg;
    notifyListeners();
  }
}
