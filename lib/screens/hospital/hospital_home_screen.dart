import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../services/emergency_service.dart';

class HospitalHomeScreen extends StatefulWidget {
  const HospitalHomeScreen({super.key});

  @override
  State<HospitalHomeScreen> createState() => _HospitalHomeScreenState();
}

class _HospitalHomeScreenState extends State<HospitalHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final EmergencyService _emergencyService = EmergencyService();
  bool _isAvailable = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.blue[600],
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.local_hospital,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  auth.user?.name ?? 'Hospital',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _isAvailable ? '🟢 Accepting Patients' : '🔴 Not Available',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ],
        ),
        actions: [
          GestureDetector(
            onTap: () {
              setState(() => _isAvailable = !_isAvailable);
              _updateAvailability(_isAvailable, auth.user?.uid ?? '');
            },
            child: Container(
              margin:
                  const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: _isAvailable ? Colors.green[600] : Colors.grey[600],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _isAvailable ? 'OPEN' : 'CLOSED',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white70),
            onPressed: () async {
              await auth.signOut();
              if (context.mounted) context.go('/auth/login');
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blue[300],
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white38,
          tabs: const [
            Tab(icon: Icon(Icons.warning_amber, size: 18), text: 'Incoming'),
            Tab(icon: Icon(Icons.directions_run, size: 18), text: 'Active'),
            Tab(icon: Icon(Icons.history, size: 18), text: 'History'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Stats Bar
          _buildStatsBar(),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Incoming (pending emergencies)
                _buildEmergencyList(
                  statuses: ['pending'],
                  emptyMessage: 'No incoming emergencies',
                  emptyIcon: Icons.inbox,
                  auth: auth,
                  showAccept: true,
                ),
                // Tab 2: Active (responded/active)
                _buildEmergencyList(
                  statuses: ['active', 'responded'],
                  emptyMessage: 'No active cases',
                  emptyIcon: Icons.check_circle_outline,
                  auth: auth,
                  showAccept: false,
                ),
                // Tab 3: History (resolved/cancelled)
                _buildEmergencyList(
                  statuses: ['resolved', 'cancelled'],
                  emptyMessage: 'No history yet',
                  emptyIcon: Icons.history,
                  auth: auth,
                  showAccept: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsBar() {
    return Container(
      color: const Color(0xFF16213E),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('emergencies')
            .snapshots(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? [];
          final pending =
              docs.where((d) => (d.data() as Map)['status'] == 'pending').length;
          final active = docs
              .where((d) =>
                  (d.data() as Map)['status'] == 'active' ||
                  (d.data() as Map)['status'] == 'responded')
              .length;
          final resolved = docs
              .where((d) => (d.data() as Map)['status'] == 'resolved')
              .length;

          return Row(
            children: [
              _statCard('$pending', 'Pending', Colors.red),
              const SizedBox(width: 8),
              _statCard('$active', 'Active', Colors.orange),
              const SizedBox(width: 8),
              _statCard('$resolved', 'Resolved', Colors.green),
              const SizedBox(width: 8),
              _statCard('${docs.length}', 'Total', Colors.blue),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmergencyList({
    required List<String> statuses,
    required String emptyMessage,
    required IconData emptyIcon,
    required AuthProvider auth,
    required bool showAccept,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('emergencies')
          .where('status', whereIn: statuses)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(emptyIcon, color: Colors.white38, size: 56),
                const SizedBox(height: 16),
                Text(
                  emptyMessage,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          );
        }

        final docs = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final emergencyId = docs[index].id;
            return _buildCaseCard(
              context: context,
              data: data,
              emergencyId: emergencyId,
              auth: auth,
              showAccept: showAccept,
            );
          },
        );
      },
    );
  }

  Widget _buildCaseCard({
    required BuildContext context,
    required Map<String, dynamic> data,
    required String emergencyId,
    required AuthProvider auth,
    required bool showAccept,
  }) {
    final emergencyType = data['emergencyType'] as String? ?? 'Unknown';
    final victimName = data['victimName'] as String? ?? 'Unknown';
    final victimPhone = data['victimPhone'] as String? ?? '';
    final victimBloodGroup = data['victimBloodGroup'] as String? ?? 'Unknown';
    final address = data['address'] as String? ?? 'Unknown';
    final status = data['status'] as String? ?? 'unknown';
    final createdAt = data['createdAt'] as Timestamp?;
    final acceptedResponderName =
        data['acceptedResponderName'] as String? ?? '';

    final formattedDate = createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(createdAt.toDate())
        : 'Unknown';

    final statusColor = _getStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(50),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getEmergencyIcon(emergencyType),
                    color: statusColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        emergencyType,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        formattedDate,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(50),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Patient Info
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _infoTile(
                          Icons.person, 'Patient', victimName),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _infoTile(
                        Icons.bloodtype,
                        'Blood',
                        victimBloodGroup,
                        valueColor: Colors.red[300],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _infoTile(Icons.phone, 'Phone', victimPhone),
                const SizedBox(height: 10),
                _infoTile(Icons.location_on, 'Location', address),
                if (acceptedResponderName.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _infoTile(
                      Icons.directions_run, 'Responder', acceptedResponderName),
                ],
              ],
            ),
          ),

          // Action Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(
              children: [
                // Call Patient Button (always visible)
                GestureDetector(
                  onTap: () => _callPatient(victimPhone),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(30),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.green.withAlpha(80)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.phone, color: Colors.green, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Call Patient',
                          style: TextStyle(
                            color: Colors.green,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (showAccept) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      // Decline
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              _declineCase(context, emergencyId),
                          child: Container(
                            padding:
                                const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.red.withAlpha(20),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: Colors.red.withAlpha(80)),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.close,
                                    color: Colors.red, size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'Decline',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Accept Patient
                      Expanded(
                        flex: 2,
                        child: GestureDetector(
                          onTap: () => _acceptPatient(
                              context, emergencyId, auth),
                          child: Container(
                            padding:
                                const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.blue[700]!,
                                  Colors.blue[400]!
                                ],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.local_hospital,
                                    color: Colors.white, size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'ACCEPT PATIENT',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                if (status == 'active' || status == 'responded') ...[
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () =>
                        _showResolveDialog(context, emergencyId),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.green[700]!,
                            Colors.green[400]!
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle,
                              color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Mark as RESOLVED',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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

  Widget _infoTile(IconData icon, String label, String value,
      {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue[300], size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 10)),
                Text(
                  value,
                  style: TextStyle(
                    color: valueColor ?? Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withAlpha(40),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(80)),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.bold)),
            Text(label,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 9)),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'resolved':
        return Colors.green;
      case 'responded':
        return Colors.blue;
      case 'active':
        return Colors.orange;
      case 'pending':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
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

  Future<void> _callPatient(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _updateAvailability(bool available, String uid) async {
    if (uid.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'isActive': available});
  }

  Future<void> _acceptPatient(
    BuildContext context,
    String emergencyId,
    AuthProvider auth,
  ) async {
    try {
      await _emergencyService.acceptEmergency(
        emergencyId: emergencyId,
        responderId: auth.user?.uid ?? '',
        responderName: auth.user?.name ?? 'Hospital',
        responderLocation: const GeoPoint(0, 0),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Patient accepted! Prepare for arrival.'),
            backgroundColor: Colors.blue,
          ),
        );
        _tabController.animateTo(1); // Switch to Active tab
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e')),
        );
      }
    }
  }

  void _declineCase(BuildContext context, String emergencyId) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Case declined.'),
        backgroundColor: Colors.grey,
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _showResolveDialog(BuildContext context, String emergencyId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F3460),
        title: const Text('Resolve Case?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'Confirm that the patient has been treated and discharged.',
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
              try {
                await _emergencyService.resolveEmergency(emergencyId);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✅ Case resolved!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  _tabController.animateTo(2); // Switch to History tab
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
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