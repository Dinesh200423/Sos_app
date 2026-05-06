// ─── Victim Home Screen with Shake to SOS + Quick Emergency Overlay ──────────
// lib/screens/victim/victim_home_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/emergency_provider.dart';
import '../../services/emergency_service.dart';
import '../../services/shake_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import 'package:geocoding/geocoding.dart';

class VictimHomeScreen extends StatefulWidget {
  const VictimHomeScreen({super.key});

  @override
  State<VictimHomeScreen> createState() => _VictimHomeScreenState();
}

class _VictimHomeScreenState extends State<VictimHomeScreen>
    with SingleTickerProviderStateMixin {
  final EmergencyService _emergencyService = EmergencyService();
  final ShakeService _shakeService = ShakeService();

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isActivating = false;
  int _countdown = 0;
  Timer? _countdownTimer;
  String? _selectedEmergencyType; // selected from overlay

  bool _shakeDialogShowing = false;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final locationProvider = context.read<LocationProvider>();
      await locationProvider.fetchCurrentLocation();

      if (locationProvider.currentPosition == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Please enable GPS location for SOS to work!'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 5),
          ),
        );
      }
      _startShakeDetection();
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _countdownTimer?.cancel();
    _shakeService.stop();
    super.dispose();
  }

  // ── Shake Detection ───────────────────────────────────────────────

  void _startShakeDetection() {
    _shakeService.start(onShakeDetected: _onShakeDetected);
  }

  void _onShakeDetected() {
    if (_isActivating || _shakeDialogShowing) return;
    setState(() => _shakeDialogShowing = true);
    _showShakeConfirmDialog();
  }

  void _showShakeConfirmDialog() {
    int countdown = 5;
    Timer? dialogTimer;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            dialogTimer ??=
                Timer.periodic(const Duration(seconds: 1), (t) {
              if (countdown <= 1) {
                t.cancel();
                if (ctx.mounted) Navigator.of(ctx).pop();
                setState(() => _shakeDialogShowing = false);
                _startSOSCountdown();
              } else {
                setDialogState(() => countdown--);
              }
            });

            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A2E),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Colors.red, width: 2),
              ),
              title: const Row(
                children: [
                  Icon(Icons.vibration, color: Colors.red, size: 28),
                  SizedBox(width: 10),
                  Text('Shake Detected!',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'SOS will be triggered automatically in:',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.red, width: 3),
                      color: Colors.red.withOpacity(0.1),
                    ),
                    child: Center(
                      child: Text('$countdown',
                          style: const TextStyle(
                              color: Colors.red,
                              fontSize: 42,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Tap CANCEL if this was accidental',
                    style:
                        TextStyle(color: Colors.white54, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    dialogTimer?.cancel();
                    Navigator.of(ctx).pop();
                    setState(() => _shakeDialogShowing = false);
                  },
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white12,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: Text('CANCEL',
                        style: TextStyle(
                            color: Colors.white70, fontSize: 15)),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    dialogTimer?.cancel();
                    Navigator.of(ctx).pop();
                    setState(() => _shakeDialogShowing = false);
                    _startSOSCountdown();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: Text('SEND SOS NOW',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      dialogTimer?.cancel();
      setState(() => _shakeDialogShowing = false);
    });
  }

  // ── SOS Countdown ─────────────────────────────────────────────────

  void _startSOSCountdown() {
    setState(() {
      _isActivating = true;
      _selectedEmergencyType = null;
      _countdown = AppConstants.sosAlertTimeoutSeconds;
    });

    // Show quick emergency type overlay immediately
    _showEmergencyTypeOverlay();

    // Start countdown — auto fires as "General Emergency" if no type selected
    _countdownTimer =
        Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdown == 1) {
        timer.cancel();
        _triggerSOS(
            emergencyType: _selectedEmergencyType ?? 'General Emergency');
      } else {
        setState(() => _countdown--);
      }
    });
  }

  void _cancelSOS() {
    _countdownTimer?.cancel();
    setState(() {
      _isActivating = false;
      _countdown = 0;
      _selectedEmergencyType = null;
    });
  }

  // ── Quick Emergency Type Overlay (Bottom Sheet) ───────────────────

  void _showEmergencyTypeOverlay() {
    showModalBottomSheet(
      context: context,
      isDismissible: false,      // can't swipe away — must pick or cancel
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _EmergencyTypeOverlay(
          countdown: _countdown,
          countdownStream: _countdownStream(),
          onTypeSelected: (type) {
            setState(() => _selectedEmergencyType = type);
            Navigator.of(ctx).pop();
            // immediately fire SOS with selected type
            _countdownTimer?.cancel();
            _triggerSOS(emergencyType: type);
          },
          onCancel: () {
            Navigator.of(ctx).pop();
            _cancelSOS();
          },
        );
      },
    );
  }

  // Stream that emits countdown value every second for the overlay
  Stream<int> _countdownStream() async* {
    while (_isActivating && _countdown > 0) {
      yield _countdown;
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  // ── Trigger SOS ───────────────────────────────────────────────────

  Future<void> _triggerSOS({required String emergencyType}) async {
    final auth = context.read<AuthProvider>();
    final locationProvider = context.read<LocationProvider>();
    final emergencyProvider = context.read<EmergencyProvider>();

    setState(() {
      _isActivating = false;
      _countdown = 0;
      _selectedEmergencyType = null;
    });

    if (auth.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please login first!'),
            backgroundColor: Colors.red),
      );
      return;
    }

    emergencyProvider.setLoading(true);

    try {
      await locationProvider.fetchCurrentLocation();
      final position = locationProvider.currentPosition;

      if (position == null) {
        emergencyProvider.setLoading(false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  '❌ Cannot get location. Enable GPS and try again!'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final geoPoint = GeoPoint(position.latitude, position.longitude);

      // Get address
      String? address;
      try {
        final placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          address = '${place.street}, ${place.locality}';
        }
      } catch (e) {
        address =
            'Location: ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      }

      final emergency = await _emergencyService.createSOS(
        victim: auth.user!,
        location: geoPoint,
        emergencyType: emergencyType,
        address: address,
      );

      emergencyProvider.setActiveEmergency(emergency);
      emergencyProvider.setLoading(false);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🚨 SOS Alert Sent! Help is on the way!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );

      context.push('/victim/sos-active/${emergency.id}');
    } catch (e) {
      emergencyProvider.setLoading(false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('❌ SOS failed: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final emergencyProvider = context.watch<EmergencyProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
  backgroundColor: const Color(0xFFD32F2F),
  title: const Text('SOS Assist', style: TextStyle(color: Colors.white)),
  actions: [
    IconButton(
      icon: const Icon(Icons.history, color: Colors.white),
      onPressed: () => context.push('/victim/history'),
    ),
    IconButton(
      icon: const Icon(Icons.logout, color: Colors.white),
      onPressed: () async {
        final auth = context.read<AuthProvider>();
        await auth.signOut();
        if (context.mounted) context.go('/auth/login');
      },
    ),
  ],
),
      body: emergencyProvider.isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.sosRed),
                  SizedBox(height: 16),
                  Text('Activating SOS...',
                      style: TextStyle(fontSize: 16)),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // ── Welcome Card ──
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: AppColors.backgroundGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, ${auth.user?.name ?? 'User'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'You are protected. Help is one tap away.',
                          style: TextStyle(
                              color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── Shake indicator ──
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Colors.green.withOpacity(0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.vibration,
                            color: Colors.green, size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '📳 Shake phone 3 times to trigger SOS automatically',
                            style: TextStyle(
                                color: Colors.green,
                                fontSize: 12,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ── SOS Button ──
                  const Text(
                    'PRESS IN EMERGENCY',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 20),

                  _isActivating
                      ? _buildCountdownButton()
                      : _buildSOSButton(),

                  const SizedBox(height: 32),

                  // ── Info Cards ──
                  Row(
                    children: [
                      _infoCard('2km', 'Volunteers\nNearby',
                          Icons.people, AppColors.safeGreen),
                      const SizedBox(width: 12),
                      _infoCard('5km', 'Hospital\nRadius',
                          Icons.local_hospital, AppColors.primary),
                      const SizedBox(width: 12),
                      _infoCard('<10s', 'Alert\nTime',
                          Icons.bolt, AppColors.warning),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ── Info Box ──
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                        )
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.sosRedLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.info_outline,
                              color: AppColors.sosRed),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Pressing SOS will alert nearby volunteers, hospitals, and ambulances with your live location.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSOSButton() {
    return ScaleTransition(
      scale: _pulseAnimation,
      child: GestureDetector(
        onTap: _startSOSCountdown,
        child: Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.sosGradient,
            boxShadow: [
              BoxShadow(
                color: AppColors.sosRed.withOpacity(0.4),
                blurRadius: 30,
                spreadRadius: 10,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sos, color: Colors.white, size: 64),
                SizedBox(height: 4),
                Text(
                  'SOS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCountdownButton() {
    return GestureDetector(
      onTap: _cancelSOS,
      child: Container(
        width: 200,
        height: 200,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.sosRed.withOpacity(0.15),
          border: Border.all(color: AppColors.sosRed, width: 4),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$_countdown',
                style: const TextStyle(
                  color: AppColors.sosRed,
                  fontSize: 72,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                'TAP TO CANCEL',
                style: TextStyle(
                  color: AppColors.sosRed,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoCard(
      String value, String label, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(value,
                style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

// ─── Emergency Type Overlay Widget ───────────────────────────────────────────

class _EmergencyTypeOverlay extends StatefulWidget {
  final int countdown;
  final Stream<int> countdownStream;
  final Function(String) onTypeSelected;
  final VoidCallback onCancel;

  const _EmergencyTypeOverlay({
    required this.countdown,
    required this.countdownStream,
    required this.onTypeSelected,
    required this.onCancel,
  });

  @override
  State<_EmergencyTypeOverlay> createState() =>
      _EmergencyTypeOverlayState();
}

class _EmergencyTypeOverlayState extends State<_EmergencyTypeOverlay> {
  String? _hoveredType;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),

          // Header with countdown
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.red, size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Select Emergency Type',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
              ),
              // Live countdown circle
              StreamBuilder<int>(
                stream: widget.countdownStream,
                initialData: widget.countdown,
                builder: (context, snapshot) {
                  final count = snapshot.data ?? widget.countdown;
                  return Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.red, width: 2),
                      color: Colors.red.withOpacity(0.15),
                    ),
                    child: Center(
                      child: Text(
                        '$count',
                        style: const TextStyle(
                            color: Colors.red,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: 8),
          const Text(
            'Tap a type below — or wait for auto-send as General Emergency',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 16),

          // Emergency type grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 1.1,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: AppConstants.emergencyTypes.length,
            itemBuilder: (context, index) {
              final type = AppConstants.emergencyTypes[index];
              final isHovered = _hoveredType == type['id'];

              return GestureDetector(
                onTap: () => widget.onTypeSelected(type['id']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: isHovered
                        ? Colors.red.withOpacity(0.3)
                        : const Color(0xFF0F3460),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isHovered ? Colors.red : Colors.white12,
                      width: isHovered ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(type['icon']!,
                          style: const TextStyle(fontSize: 28)),
                      const SizedBox(height: 6),
                      Text(
                        type['label']!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Cancel button
          GestureDetector(
            onTap: widget.onCancel,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white24),
              ),
              child: const Center(
                child: Text(
                  'Cancel SOS',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}