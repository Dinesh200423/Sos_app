// ─── SOS Active Screen with Multiple Volunteers ───────────────────────────────
// lib/screens/victim/sos_active_screen.dart

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../services/emergency_service.dart';
import '../../models/emergency_model.dart';

class SOSActiveScreen extends StatelessWidget {
  final String emergencyId;
  const SOSActiveScreen({super.key, required this.emergencyId});

  @override
  Widget build(BuildContext context) {
    final emergencyService = EmergencyService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.sosRed,
        title: const Text('SOS Active'),
        automaticallyImplyLeading: false,
      ),
      body: StreamBuilder<EmergencyModel?>(
        stream: emergencyService.watchEmergency(emergencyId),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final emergency = snapshot.data;
          if (emergency == null) {
            return const Center(child: Text('Emergency not found'));
          }

          // Auto-navigate when resolved
          if (emergency.status == 'resolved') {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Emergency has been resolved!'),
                    backgroundColor: Colors.green,
                  ),
                );
                context.go('/victim');
              }
            });
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // ── SOS Icon ──
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.sosRed.withOpacity(0.1),
                    border: Border.all(color: AppColors.sosRed, width: 3),
                  ),
                  child: const Center(
                    child: Icon(Icons.sos, size: 60, color: AppColors.sosRed),
                  ),
                ),
                const SizedBox(height: 24),

                Text(emergency.typeLabel,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _statusBadge(emergency.status),
                const SizedBox(height: 24),

                // ── Responders Section ──
                if (emergency.responders.isEmpty) ...[
                  const Text('Notifying nearby responders...',
                      style: TextStyle(color: AppColors.textSecondary)),
                ] else ...[
                  // Responders count header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.people, color: Colors.green, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          '${emergency.responders.length} Volunteer${emergency.responders.length > 1 ? 's' : ''} Responding',
                          style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                              fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Responders list
                  ...emergency.responders.map((responder) =>
                      _ResponderCard(
                        responder: responder,
                        emergencyId: emergencyId,
                      )),

                  const SizedBox(height: 16),
                ],

                // ── Need More Help Button ──
                if (emergency.responders.isNotEmpty &&
                    emergency.status != 'resolved') ...[
                  if (!emergency.needMoreHelp) ...[
                    // Show "Need More Help?" button
                    GestureDetector(
                      onTap: () async {
                        await emergencyService.requestMoreHelp(emergencyId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  '📣 Alert reopened! More volunteers can now join.'),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.orange.withOpacity(0.5)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_circle_outline,
                                color: Colors.orange, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Need More Help?',
                              style: TextStyle(
                                  color: Colors.orange,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    // Showing "Waiting for more volunteers"
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: Colors.orange.withOpacity(0.7)),
                      ),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.orange),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Waiting for more volunteers...',
                                style: TextStyle(
                                    color: Colors.orange,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${emergency.responders.length} / ${emergency.maxResponders} volunteers joined',
                            style: const TextStyle(
                                color: Colors.orange, fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () async {
                              await emergencyService
                                  .cancelMoreHelp(emergencyId);
                            },
                            child: const Text('Cancel request',
                                style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                    decoration: TextDecoration.underline)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],

                // ── Cancel SOS Button ──
                if (emergency.status != 'resolved')
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.sosRed,
                      side: const BorderSide(color: AppColors.sosRed),
                    ),
                    onPressed: () async {
                      await emergencyService.cancelEmergency(emergencyId);
                      if (context.mounted) context.go('/victim');
                    },
                    child: const Text('Cancel SOS'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color color;
    String label;
    switch (status) {
      case 'responded':
        color = AppColors.safeGreen;
        label = '✅ Responder on the way';
        break;
      case 'resolved':
        color = AppColors.primary;
        label = '✅ Emergency Resolved';
        break;
      case 'active':
        color = AppColors.warning;
        label = '🔍 Searching for responders...';
        break;
      default:
        color = AppColors.textSecondary;
        label = '⏳ Alert sent, awaiting response';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }
}

// ─── Responder Card Widget ────────────────────────────────────────────────────
class _ResponderCard extends StatelessWidget {
  final ResponderInfo responder;
  final String emergencyId;

  const _ResponderCard({
    required this.responder,
    required this.emergencyId,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('emergencies')
          .doc(emergencyId)
          .snapshots(),
      builder: (context, snapshot) {
        // Get live location of this responder from the responders list
        GeoPoint? liveLocation;
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          final respondersList = data['responders'] as List<dynamic>? ?? [];
          final match = respondersList.firstWhere(
            (r) => (r as Map<String, dynamic>)['id'] == responder.id,
            orElse: () => null,
          );
          if (match != null) {
            liveLocation = (match as Map<String, dynamic>)['location'] as GeoPoint?;
          }
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.green.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person, color: Colors.green),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(responder.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                        const Text('🟢 En Route to you',
                            style: TextStyle(
                                color: Colors.green, fontSize: 12)),
                      ],
                    ),
                  ),
                  // Live dot
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        color: Colors.green, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                  const Text('LIVE',
                      style: TextStyle(
                          color: Colors.green,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ],
              ),

              // Live location
              if (liveLocation != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.gps_fixed, size: 13, color: Colors.grey),
                    const SizedBox(width: 6),
                    Text(
                      'Lat: ${liveLocation.latitude.toStringAsFixed(5)}, '
                      'Lng: ${liveLocation.longitude.toStringAsFixed(5)}',
                      style:
                          const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _openMaps(liveLocation!),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.blue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.map, color: Colors.white, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Track ${responder.name} on Google Maps',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text('Getting responder location...',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _openMaps(GeoPoint location) async {
    final geoUri = Uri.parse(
        'geo:${location.latitude},${location.longitude}'
        '?q=${location.latitude},${location.longitude}');
    if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
    } else {
      final fallback = Uri.parse(
          'https://maps.google.com/?q=${location.latitude},${location.longitude}');
      await launchUrl(fallback, mode: LaunchMode.externalApplication);
    }
  }
}