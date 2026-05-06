// ─── Shake Detection Service ──────────────────────────────────────────────────
// lib/services/shake_service.dart

import 'dart:async';
import 'dart:math';
import 'package:sensors_plus/sensors_plus.dart';

class ShakeService {
  static const double _shakeThreshold = 15.0; // sensitivity
  static const int _shakeCountRequired = 3;   // shakes needed
  static const int _shakeResetMs = 1500;       // reset window in ms

  StreamSubscription<AccelerometerEvent>? _subscription;
  int _shakeCount = 0;
  DateTime? _lastShakeTime;
  VoidCallback? _onShakeDetected;

  bool _isRunning = false;

  // ── Start listening ───────────────────────────────────────────────
  void start({required VoidCallback onShakeDetected}) {
    if (_isRunning) return;
    _isRunning = true;
    _onShakeDetected = onShakeDetected;
    _shakeCount = 0;

    _subscription = accelerometerEventStream(
      samplingPeriod: SensorInterval.normalInterval,
    ).listen(_onAccelerometerEvent);
  }

  // ── Stop listening ────────────────────────────────────────────────
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _isRunning = false;
    _shakeCount = 0;
  }

  // ── Process accelerometer data ────────────────────────────────────
  void _onAccelerometerEvent(AccelerometerEvent event) {
    // Calculate total acceleration magnitude
    final double acceleration = sqrt(
      event.x * event.x +
      event.y * event.y +
      event.z * event.z,
    ) - 9.8; // subtract gravity

    if (acceleration.abs() > _shakeThreshold) {
      final now = DateTime.now();

      // Reset count if too much time passed since last shake
      if (_lastShakeTime != null &&
          now.difference(_lastShakeTime!).inMilliseconds > _shakeResetMs) {
        _shakeCount = 0;
      }

      _lastShakeTime = now;
      _shakeCount++;

      if (_shakeCount >= _shakeCountRequired) {
        _shakeCount = 0; // reset after trigger
        _onShakeDetected?.call();
      }
    }
  }

  bool get isRunning => _isRunning;
}

// typedef for void callback
typedef VoidCallback = void Function();