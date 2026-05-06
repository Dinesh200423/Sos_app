// ─── Emergency Request Screen with Auto Live Location Sharing ────────────────
// lib/screens/volunteer/emergency_request_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/auth_provider.dart';
import '../../services/emergency_service.dart';
import '../../services/location_service.dart';

class EmergencyRequestScreen extends StatefulWidget {
  final String emergencyId;

  const EmergencyRequestScreen({
    super.key,
    required this.emergencyId,
  });

  @override
  State<EmergencyRequestScreen> createState() =>
      _EmergencyRequestScreenState();
}

class _EmergencyRequestScreenState extends State<EmergencyRequestScreen> {
  final EmergencyService _emergencyService = EmergencyService();
  final LocationService _locationService = LocationService();
  bool _isResolving = false;

  // ── Live location tracking ──
  Timer? _locationTimer;
  bool _isSharingLocation = false;
  double? _myLat;
  double? _myLng;

  @override
  void initState() {
    super.initState();
    _startLiveLocationSharing();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  // Starts sharing location every 5 seconds automatically
  void _startLiveLocationSharing() {
    _updateLocation(); // immediate first update
    _locationTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _updateLocation();
    });
  }

  Future<void> _updateLocation() async {
    try {
      final position = await _locationService.getCurrentPosition();
      if (position == null) return;

      // Save responder location directly to the emergency document
      await FirebaseFirestore.instance
          .collection('emergencies')
          .doc(widget.emergencyId)
          .update({
        'responderLocation':
            GeoPoint(position.latitude, position.longitude),
        'responderLastUpdated': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        setState(() {
          _isSharingLocation = true;
          _myLat = position.latitude;
          _myLng = position.longitude;
        });
      }
    } catch (e) {
      debugPrint('Location update error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // ignore: unused_local_variable
    final auth = context.read<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('emergencies')
            .doc(widget.emergencyId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final emergencyType =
              data['emergencyType'] as String? ?? 'Emergency';
          final victimName = data['victimName'] as String? ?? 'Unknown';
          final victimPhone = data['victimPhone'] as String? ?? '';
          final victimBloodGroup =
              data['victimBloodGroup'] as String? ?? 'Unknown';
          final address = data['address'] as String? ?? 'Location shared';
          final status = data['status'] as String? ?? 'active';
          final location = data['location'] as GeoPoint?;
          final createdAt = data['createdAt'] as Timestamp?;
          final timeAgo = createdAt != null
              ? _getTimeAgo(createdAt.toDate())
              : 'Just now';

          return SafeArea(
            child: Column(
              children: [
                // ── Top Bar ──
                Container(
                  color: const Color(0xFF16213E),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => context.pop(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(20),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.arrow_back,
                              color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Emergency Response',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text('🔴 ACTIVE',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // ── Emergency Type Card ──
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.red[800]!, Colors.red[500]!],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.red.withAlpha(100),
                                  blurRadius: 15,
                                  spreadRadius: 2),
                            ],
                          ),
                          child: Column(
                            children: [
                              Icon(_getEmergencyIcon(emergencyType),
                                  color: Colors.white, size: 48),
                              const SizedBox(height: 8),
                              Text(emergencyType,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text('Reported $timeAgo',
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 13)),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ── MY LIVE LOCATION STATUS CARD ──
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _isSharingLocation
                                ? Colors.green.withOpacity(0.15)
                                : Colors.orange.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: _isSharingLocation
                                    ? Colors.green
                                    : Colors.orange),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isSharingLocation
                                    ? Icons.location_on
                                    : Icons.location_searching,
                                color: _isSharingLocation
                                    ? Colors.green
                                    : Colors.orange,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isSharingLocation
                                          ? '📡 Sharing your live location to victim'
                                          : '📡 Getting your location...',
                                      style: TextStyle(
                                          color: _isSharingLocation
                                              ? Colors.green
                                              : Colors.orange,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    if (_isSharingLocation &&
                                        _myLat != null &&
                                        _myLng != null)
                                      Text(
                                        'Lat: ${_myLat!.toStringAsFixed(5)}, Lng: ${_myLng!.toStringAsFixed(5)}',
                                        style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 11),
                                      ),
                                  ],
                                ),
                              ),
                              if (_isSharingLocation)
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle),
                                ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ── Victim Info Card ──
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F3460),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.person,
                                      color: Colors.blue, size: 18),
                                  SizedBox(width: 8),
                                  Text('Victim Information',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold)),
                                ],
                              ),
                              const Divider(color: Colors.white24, height: 20),
                              _infoRow('Name', victimName, Icons.person),
                              const SizedBox(height: 10),
                              _infoRow('Phone', victimPhone, Icons.phone),
                              const SizedBox(height: 10),
                              _infoRow('Blood Group', victimBloodGroup,
                                  Icons.bloodtype,
                                  valueColor: Colors.red[300]),
                              const SizedBox(height: 10),
                              _infoRow(
                                  'Location', address, Icons.location_on),
                                  if (location != null) ...[
  const SizedBox(height: 10),
  _infoRow(
    'Victim Lat/Lng',
    '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
    Icons.gps_fixed,
    valueColor: Colors.orange[300],
  ),
],
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ── Action Buttons ──
                        _actionButton(
                          icon: Icons.phone,
                          label: 'Call Victim',
                          color: Colors.green[600]!,
                          onTap: () => _callVictim(victimPhone),
                        ),
                        const SizedBox(height: 12),
                        _actionButton(
                          icon: Icons.navigation,
                          label: 'Navigate to Victim',
                          color: Colors.blue[600]!,
                          onTap: () => _navigateToVictim(location),
                        ),

                        const SizedBox(height: 24),

                        // ── Resolve Emergency Button ──
                        GestureDetector(
                          onTap: _isResolving
                              ? null
                              : () => _showResolveDialog(context),
                          child: Container(
                            width: double.infinity,
                            padding:
                                const EdgeInsets.symmetric(vertical: 18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: _isResolving
                                    ? [Colors.grey, Colors.grey]
                                    : [
                                        Colors.green[700]!,
                                        Colors.green[400]!
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.green.withAlpha(80),
                                    blurRadius: 10),
                              ],
                            ),
                            child: Center(
                              child: _isResolving
                                  ? const CircularProgressIndicator(
                                      color: Colors.white)
                                  : const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.check_circle,
                                            color: Colors.white, size: 24),
                                        SizedBox(width: 10),
                                        Text('Mark as RESOLVED',
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // ── Status Timeline ──
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F3460),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Status Timeline',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              _timelineItem(
                                  'SOS Alert Sent', timeAgo, Colors.red, true),
                              _timelineItem('Volunteer Assigned',
                                  'You accepted', Colors.orange, true),
                              _timelineItem(
                                'En Route to Victim',
                                _isSharingLocation
                                    ? '📡 Sharing live location'
                                    : 'In progress',
                                Colors.blue,
                                status == 'responded' || status == 'resolved',
                              ),
                              _timelineItem('Emergency Resolved', 'Pending',
                                  Colors.green, status == 'resolved'),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoRow(String label, String value, IconData icon,
      {Color? valueColor}) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue[300], size: 16),
        const SizedBox(width: 10),
        Text('$label: ',
            style: const TextStyle(color: Colors.white54, fontSize: 13)),
        Expanded(
          child: Text(value,
              style: TextStyle(
                  color: valueColor ?? Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withAlpha(30),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withAlpha(100)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _timelineItem(
      String title, String subtitle, Color color, bool completed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
                color: completed ? color : Colors.grey[800],
                shape: BoxShape.circle),
            child: Icon(
                completed ? Icons.check : Icons.circle_outlined,
                color: Colors.white,
                size: 16),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      color: completed ? Colors.white : Colors.white38,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
              Text(subtitle,
                  style: TextStyle(
                      color: completed ? Colors.white54 : Colors.white24,
                      fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  IconData _getEmergencyIcon(String type) {
    switch (type.toLowerCase()) {
      case 'fire':
        return Icons.local_fire_department;
      case 'medical':
        return Icons.medical_services;
      case 'road accident':
      case 'accident':
        return Icons.car_crash;
      case 'flood':
      case 'disaster':
        return Icons.flood;
      default:
        return Icons.warning_amber;
    }
  }

  String _getTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    return '${diff.inHours} hrs ago';
  }

  Future<void> _callVictim(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Cannot make call')));
      }
    }
  }

  Future<void> _navigateToVictim(GeoPoint? location) async {
  if (location == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Location not available')),
    );
    return;
  }
  // Use geo: URI first — opens Google Maps directly on Android
  final geoUri = Uri.parse(
    'geo:${location.latitude},${location.longitude}?q=${location.latitude},${location.longitude}',
  );
  if (await canLaunchUrl(geoUri)) {
    await launchUrl(geoUri, mode: LaunchMode.externalApplication);
  } else {
    final fallback = Uri.parse(
      'https://maps.google.com/?q=${location.latitude},${location.longitude}',
    );
    await launchUrl(fallback, mode: LaunchMode.externalApplication);
  }
}

  void _showResolveDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F3460),
        title: const Text('Resolve Emergency?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'Confirm that the emergency has been handled and the victim is safe.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[600]),
            onPressed: () async {
              Navigator.pop(ctx);
              _locationTimer?.cancel(); // stop location sharing on resolve
              setState(() => _isResolving = true);
              try {
                await _emergencyService.resolveEmergency(widget.emergencyId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✅ Emergency resolved! Great work!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  context.go('/volunteer');
                }
              } catch (e) {
                if (mounted) {
                  setState(() => _isResolving = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')));
                }
              }
            },
            child: const Text('Yes, Resolved',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}