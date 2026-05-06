// ─── Emergency History Screen ─────────────────────────────────────────────────
// lib/screens/victim/emergency_history_screen.dart

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EmergencyHistoryScreen extends StatelessWidget {
  const EmergencyHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        elevation: 0,
        leading: GestureDetector(
          onTap: () => context.pop(),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
          ),
        ),
        title: const Text(
          'My Emergency History',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        // ── FIX: Removed .orderBy() — causes composite index error ──
        // Sorting is done in Dart instead (see below)
        stream: FirebaseFirestore.instance
            .collection('emergencies')
            .where('victimId', isEqualTo: uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Error loading history.\nPlease try again.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 14),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyView();
          }

          // ── Sort by createdAt in Dart — no index needed ──
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final aTime = (a.data() as Map)['createdAt'] as Timestamp?;
              final bTime = (b.data() as Map)['createdAt'] as Timestamp?;
              if (aTime == null || bTime == null) return 0;
              return bTime.compareTo(aTime); // descending
            });

          return Column(
            children: [
              _buildSummaryStats(docs),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final emergencyId = docs[index].id;
                    return _buildHistoryCard(context, data, emergencyId, index);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSummaryStats(List<QueryDocumentSnapshot> docs) {
    final total = docs.length;
    final resolved =
        docs.where((d) => (d.data() as Map)['status'] == 'resolved').length;
    final active = docs
        .where((d) =>
            (d.data() as Map)['status'] == 'active' ||
            (d.data() as Map)['status'] == 'pending' ||
            (d.data() as Map)['status'] == 'responded')
        .length;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F3460),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _summaryTile('$total', 'Total', Colors.blue),
          _divider(),
          _summaryTile('$resolved', 'Resolved', Colors.green),
          _divider(),
          _summaryTile('$active', 'Active', Colors.orange),
        ],
      ),
    );
  }

  Widget _summaryTile(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 28,
                  fontWeight: FontWeight.bold)),
          Text(label,
              style:
                  const TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(height: 40, width: 1, color: Colors.white24);
  }

  Widget _buildHistoryCard(
    BuildContext context,
    Map<String, dynamic> data,
    String emergencyId,
    int index,
  ) {
    final emergencyType = data['emergencyType'] as String? ?? 'Unknown';
    final status = data['status'] as String? ?? 'unknown';
    final address = data['address'] as String? ?? 'Location not available';
    final createdAt = data['createdAt'] as Timestamp?;
    final resolvedAt = data['resolvedAt'] as Timestamp?;
    final acceptedResponderName =
        data['acceptedResponderName'] as String? ?? '';

    final formattedDate = createdAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(createdAt.toDate())
        : 'Unknown date';

    final duration = (createdAt != null && resolvedAt != null)
        ? _getDuration(createdAt.toDate(), resolvedAt.toDate())
        : null;

    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F3460),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withAlpha(80), width: 1.5),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: statusColor.withAlpha(30),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(50),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_getEmergencyIcon(emergencyType),
                      color: statusColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(emergencyType,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      Text(formattedDate,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(50),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withAlpha(100)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, color: statusColor, size: 12),
                      const SizedBox(width: 4),
                      Text(status.toUpperCase(),
                          style: TextStyle(
                              color: statusColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Details
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _detailRow(Icons.location_on, 'Location', address,
                    Colors.blue[300]!),
                if (acceptedResponderName.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _detailRow(Icons.person_pin, 'Responder',
                      acceptedResponderName, Colors.green[300]!),
                ],
                if (duration != null) ...[
                  const SizedBox(height: 10),
                  _detailRow(Icons.timer, 'Response Time', duration,
                      Colors.orange[300]!),
                ],
                if (status == 'resolved') ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(30),
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: Colors.green.withAlpha(80)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle,
                            color: Colors.green, size: 16),
                        SizedBox(width: 6),
                        Text('Successfully Resolved',
                            style: TextStyle(
                                color: Colors.green,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
                if (status == 'pending' ||
                    status == 'active' ||
                    status == 'responded') ...[
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () =>
                        context.push('/victim/sos-active/$emergencyId'),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.orange.withAlpha(30),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: Colors.orange.withAlpha(80)),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.visibility,
                              color: Colors.orange, size: 16),
                          SizedBox(width: 6),
                          Text('View Active Emergency',
                              style: TextStyle(
                                  color: Colors.orange,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
      IconData icon, String label, String value, Color iconColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: iconColor, size: 16),
        const SizedBox(width: 10),
        Text('$label: ',
            style:
                const TextStyle(color: Colors.white54, fontSize: 13)),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: Colors.blue.withAlpha(30), shape: BoxShape.circle),
            child: const Icon(Icons.history, size: 64, color: Colors.blue),
          ),
          const SizedBox(height: 20),
          const Text('No Emergency History',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Your past SOS alerts will\nappear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 14)),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'resolved': return Colors.green;
      case 'responded': return Colors.blue;
      case 'active': return Colors.orange;
      case 'pending': return Colors.red;
      case 'cancelled': return Colors.grey;
      default: return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'resolved': return Icons.check_circle;
      case 'responded': return Icons.directions_run;
      case 'active': return Icons.warning_amber;
      case 'pending': return Icons.hourglass_empty;
      case 'cancelled': return Icons.cancel;
      default: return Icons.help_outline;
    }
  }

  IconData _getEmergencyIcon(String type) {
    switch (type.toLowerCase()) {
      case 'fire': return Icons.local_fire_department;
      case 'medical': return Icons.medical_services;
      case 'road accident':
      case 'accident': return Icons.car_crash;
      case 'flood':
      case 'disaster': return Icons.flood;
      default: return Icons.warning_amber;
    }
  }

  String _getDuration(DateTime start, DateTime end) {
    final diff = end.difference(start);
    if (diff.inMinutes < 1) return 'Less than a minute';
    if (diff.inMinutes < 60) return '${diff.inMinutes} minutes';
    return '${diff.inHours} hr ${diff.inMinutes % 60} min';
  }
}