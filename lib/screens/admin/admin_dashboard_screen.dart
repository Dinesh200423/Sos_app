// ─── Admin Dashboard Screen ───────────────────────────────────────────────────
// lib/screens/admin/admin_dashboard_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/auth_provider.dart';
import '../../services/emergency_service.dart';
import '../../models/emergency_model.dart';
import '../../models/user_model.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final EmergencyService _emergencyService = EmergencyService();
  String _searchQuery = '';
  String _roleFilter = 'all';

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
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161B22),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.purple[700],
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.admin_panel_settings,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(auth.user?.name ?? 'Admin',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold)),
                const Text('Administrator',
                    style: TextStyle(fontSize: 11, color: Colors.white54)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white54),
            onPressed: () async {
              await auth.signOut();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.purple[400],
          labelColor: Colors.purple[300],
          unselectedLabelColor: Colors.white38,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard), text: 'Overview'),
            Tab(icon: Icon(Icons.people), text: 'Users'),
            Tab(icon: Icon(Icons.warning_amber), text: 'Live Monitor'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildUsersTab(),
          _buildLiveMonitorTab(),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  // TAB 1 — OVERVIEW
  // ════════════════════════════════════════════════════════════════════
  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── User Stats ──
          _sectionTitle('User Statistics'),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return _loadingCard();

              final docs = snapshot.data!.docs;
              final total = docs.length;
              final victims = docs
                  .where((d) =>
                      (d.data() as Map)['role'] == 'victim')
                  .length;
              final volunteers = docs
                  .where((d) =>
                      (d.data() as Map)['role'] == 'volunteer')
                  .length;
              final hospitals = docs
                  .where((d) =>
                      (d.data() as Map)['role'] == 'hospital')
                  .length;
              final active = docs
                  .where((d) =>
                      (d.data() as Map)['isActive'] == true)
                  .length;
              final blocked = docs
                  .where((d) =>
                      (d.data() as Map)['isActive'] == false)
                  .length;

              return Column(
                children: [
                  Row(
                    children: [
                      _overviewCard('Total Users', '$total',
                          Icons.people, Colors.blue),
                      const SizedBox(width: 12),
                      _overviewCard('Active', '$active',
                          Icons.check_circle, Colors.green),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _overviewCard('Victims', '$victims',
                          Icons.person, Colors.orange),
                      const SizedBox(width: 12),
                      _overviewCard('Volunteers', '$volunteers',
                          Icons.volunteer_activism, Colors.teal),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _overviewCard('Hospitals', '$hospitals',
                          Icons.local_hospital, Colors.red),
                      const SizedBox(width: 12),
                      _overviewCard('Blocked', '$blocked',
                          Icons.block, Colors.grey),
                    ],
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 24),

          // ── Emergency Stats ──
          _sectionTitle('Emergency Statistics'),
          const SizedBox(height: 12),
          FutureBuilder<Map<String, int>>(
            future: _emergencyService.getEmergencyStats(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return _loadingCard();
              final s = snapshot.data!;
              return Column(
                children: [
                  Row(
                    children: [
                      _overviewCard('Total', '${s['total']}',
                          Icons.bar_chart, Colors.purple),
                      const SizedBox(width: 12),
                      _overviewCard('Resolved', '${s['resolved']}',
                          Icons.task_alt, Colors.green),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _overviewCard('Active', '${s['active']}',
                          Icons.warning, Colors.red),
                      const SizedBox(width: 12),
                      _overviewCard('Pending', '${s['pending']}',
                          Icons.hourglass_empty, Colors.orange),
                    ],
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 24),

          // ── Live Emergency Count ──
          _sectionTitle('Live Emergency Count'),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('emergencies')
                .where('status',
                    whereIn: ['pending', 'active', 'responded'])
                .snapshots(),
            builder: (context, snapshot) {
              final count = snapshot.data?.docs.length ?? 0;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: count > 0
                      ? Colors.red.withOpacity(0.15)
                      : Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: count > 0
                        ? Colors.red.withOpacity(0.5)
                        : Colors.green.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      count > 0
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle,
                      color: count > 0 ? Colors.red : Colors.green,
                      size: 40,
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          count > 0
                              ? '$count Active Emergency Alert${count > 1 ? 's' : ''}'
                              : 'All Clear — No Active Emergencies',
                          style: TextStyle(
                            color: count > 0 ? Colors.red : Colors.green,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          count > 0
                              ? 'Immediate attention required'
                              : 'System is running normally',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  // TAB 2 — USER MANAGEMENT
  // ════════════════════════════════════════════════════════════════════
  Widget _buildUsersTab() {
    return Column(
      children: [
        // ── Search + Filter ──
        Container(
          color: const Color(0xFF161B22),
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Search bar
              TextField(
                onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search by name, email or phone...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  prefixIcon: const Icon(Icons.search, color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF0D1117),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 10),
              // Role filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('All', 'all'),
                    _filterChip('Victims', 'victim'),
                    _filterChip('Volunteers', 'volunteer'),
                    _filterChip('Hospitals', 'hospital'),
                    _filterChip('Blocked', 'blocked'),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ── Users List ──
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(
                    child: CircularProgressIndicator(color: Colors.purple));
              }

              var docs = snapshot.data!.docs;

              // Apply role filter
              if (_roleFilter == 'blocked') {
                docs = docs
                    .where((d) =>
                        (d.data() as Map)['isActive'] == false)
                    .toList();
              } else if (_roleFilter != 'all') {
                docs = docs
                    .where((d) =>
                        (d.data() as Map)['role'] == _roleFilter)
                    .toList();
              }

              // Apply search
              if (_searchQuery.isNotEmpty) {
                docs = docs.where((d) {
                  final data = d.data() as Map<String, dynamic>;
                  final name =
                      (data['name'] as String? ?? '').toLowerCase();
                  final email =
                      (data['email'] as String? ?? '').toLowerCase();
                  final phone =
                      (data['phone'] as String? ?? '').toLowerCase();
                  return name.contains(_searchQuery) ||
                      email.contains(_searchQuery) ||
                      phone.contains(_searchQuery);
                }).toList();
              }

              if (docs.isEmpty) {
                return const Center(
                  child: Text('No users found',
                      style: TextStyle(color: Colors.white54)),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final data = docs[index].data() as Map<String, dynamic>;
                  final user = UserModel.fromMap(data, docs[index].id);
                  return _userCard(context, user);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _userCard(BuildContext context, UserModel user) {
    final roleColor = _getRoleColor(user.role);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: user.isActive
              ? Colors.white12
              : Colors.red.withOpacity(0.4),
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: roleColor.withOpacity(0.2),
          child: Text(
            user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
            style: TextStyle(
                color: roleColor, fontWeight: FontWeight.bold),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(user.name,
                  style: TextStyle(
                      color: user.isActive ? Colors.white : Colors.white38,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: roleColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(user.role.toUpperCase(),
                  style:
                      TextStyle(color: roleColor, fontSize: 9)),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(user.email,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 12)),
            Text(user.phone,
                style: const TextStyle(
                    color: Colors.white38, fontSize: 11)),
            if (user.bloodGroup != null)
              Text('Blood: ${user.bloodGroup}',
                  style: const TextStyle(
                      color: Colors.redAccent, fontSize: 11)),
            if (!user.isActive)
              const Text('🚫 BLOCKED',
                  style: TextStyle(
                      color: Colors.red,
                      fontSize: 11,
                      fontWeight: FontWeight.bold)),
          ],
        ),
        trailing: PopupMenuButton<String>(
          color: const Color(0xFF161B22),
          icon: const Icon(Icons.more_vert, color: Colors.white54),
          onSelected: (value) =>
              _handleUserAction(context, user, value),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'view',
              child: Row(
                children: [
                  Icon(Icons.visibility, color: Colors.blue, size: 18),
                  SizedBox(width: 8),
                  Text('View Details',
                      style: TextStyle(color: Colors.white)),
                ],
              ),
            ),
            PopupMenuItem(
              value: user.isActive ? 'block' : 'unblock',
              child: Row(
                children: [
                  Icon(
                    user.isActive ? Icons.block : Icons.check_circle,
                    color:
                        user.isActive ? Colors.orange : Colors.green,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    user.isActive ? 'Block User' : 'Unblock User',
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, color: Colors.red, size: 18),
                  SizedBox(width: 8),
                  Text('Delete User',
                      style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleUserAction(
      BuildContext context, UserModel user, String action) async {
    switch (action) {
      case 'view':
        _showUserDetails(context, user);
        break;

      case 'block':
        final confirm = await _showConfirmDialog(
          context,
          'Block User',
          'Block ${user.name}? They will not be able to use the app.',
          Colors.orange,
        );
        if (confirm == true) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .update({'isActive': false});
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${user.name} has been blocked.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
        break;

      case 'unblock':
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'isActive': true});
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${user.name} has been unblocked.'),
              backgroundColor: Colors.green,
            ),
          );
        }
        break;

      case 'delete':
        final confirm = await _showConfirmDialog(
          context,
          'Delete User',
          'Permanently delete ${user.name}? This cannot be undone.',
          Colors.red,
        );
        if (confirm == true) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .delete();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${user.name} has been deleted.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
        break;
    }
  }

  void _showUserDetails(BuildContext context, UserModel user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161B22),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor:
                      _getRoleColor(user.role).withOpacity(0.2),
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                    style: TextStyle(
                        color: _getRoleColor(user.role),
                        fontSize: 22,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      Text(user.role.toUpperCase(),
                          style: TextStyle(
                              color: _getRoleColor(user.role),
                              fontSize: 12)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: user.isActive
                        ? Colors.green.withOpacity(0.2)
                        : Colors.red.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    user.isActive ? 'ACTIVE' : 'BLOCKED',
                    style: TextStyle(
                        color: user.isActive ? Colors.green : Colors.red,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const Divider(color: Colors.white12, height: 24),
            _detailRow(Icons.email, 'Email', user.email),
            _detailRow(Icons.phone, 'Phone', user.phone),
            if (user.bloodGroup != null)
              _detailRow(Icons.bloodtype, 'Blood Group', user.bloodGroup!),
            _detailRow(Icons.calendar_today, 'Joined',
                '${user.createdAt.day}/${user.createdAt.month}/${user.createdAt.year}'),
            _detailRow(Icons.verified_user, 'Verified',
                user.isVerified ? 'Yes' : 'No'),
            const SizedBox(height: 16),
            // Call button
            GestureDetector(
              onTap: () async {
                final uri = Uri.parse('tel:${user.phone}');
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.withOpacity(0.4)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.phone, color: Colors.green, size: 18),
                    SizedBox(width: 8),
                    Text('Call User',
                        style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  // TAB 3 — LIVE EMERGENCY MONITOR
  // ════════════════════════════════════════════════════════════════════
  Widget _buildLiveMonitorTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('emergencies')
          .where('status', whereIn: ['pending', 'active', 'responded'])
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.purple));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_outline,
                      color: Colors.green, size: 64),
                ),
                const SizedBox(height: 16),
                const Text('All Clear!',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold)),
                const Text('No active emergencies right now.',
                    style: TextStyle(color: Colors.white54)),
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
            final emergency =
                EmergencyModel.fromMap(data, docs[index].id);
            return _emergencyMonitorCard(context, emergency, docs[index].id);
          },
        );
      },
    );
  }

  Widget _emergencyMonitorCard(
      BuildContext context, EmergencyModel e, String docId) {
    final statusColor = _statusColor(e.status);
    final elapsed = DateTime.now().difference(e.createdAt);
    final elapsedStr = elapsed.inMinutes < 1
        ? 'Just now'
        : elapsed.inMinutes < 60
            ? '${elapsed.inMinutes} min ago'
            : '${elapsed.inHours} hrs ago';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withOpacity(0.4), width: 1.5),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.15),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Text(e.typeIcon, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.typeLabel,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15)),
                      Text(elapsedStr,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: statusColor.withOpacity(0.5)),
                  ),
                  child: Text(e.status.toUpperCase(),
                      style: TextStyle(
                          color: statusColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),

          // Details
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _monitorRow(Icons.person, 'Victim', e.victimName),
                const SizedBox(height: 6),
                _monitorRow(Icons.phone, 'Phone', e.victimPhone),
                const SizedBox(height: 6),
                _monitorRow(Icons.location_on, 'Location',
                    e.address ?? 'Location captured'),
                if (e.acceptedResponderName != null) ...[
                  const SizedBox(height: 6),
                  _monitorRow(Icons.volunteer_activism, 'Responder',
                      e.acceptedResponderName!),
                ] else ...[
                  const SizedBox(height: 6),
                  _monitorRow(
                      Icons.hourglass_empty, 'Responder', 'Not yet assigned'),
                ],
              ],
            ),
          ),

          // Admin Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(
              children: [
                // Force Resolve
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final confirm = await _showConfirmDialog(
                        context,
                        'Force Resolve',
                        'Force resolve this emergency? Use only if the system is stuck.',
                        Colors.green,
                      );
                      if (confirm == true) {
                        await _emergencyService.resolveEmergency(docId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Emergency force resolved.'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.green.withOpacity(0.4)),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.task_alt,
                              color: Colors.green, size: 16),
                          SizedBox(width: 6),
                          Text('Force Resolve',
                              style: TextStyle(
                                  color: Colors.green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Cancel Emergency
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final confirm = await _showConfirmDialog(
                        context,
                        'Cancel Emergency',
                        'Cancel this emergency alert?',
                        Colors.red,
                      );
                      if (confirm == true) {
                        await _emergencyService.cancelEmergency(docId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Emergency cancelled.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: Colors.red.withOpacity(0.4)),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.cancel, color: Colors.red, size: 16),
                          SizedBox(width: 6),
                          Text('Cancel Alert',
                              style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Shared Helpers ────────────────────────────────────────────────

  Widget _overviewCard(
      String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(
                        color: color,
                        fontSize: 24,
                        fontWeight: FontWeight.bold)),
                Text(label,
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(title,
        style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold));
  }

  Widget _loadingCard() {
    return const Center(
        child: Padding(
      padding: EdgeInsets.all(20),
      child: CircularProgressIndicator(color: Colors.purple),
    ));
  }

  Widget _filterChip(String label, String value) {
    final selected = _roleFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _roleFilter = value),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? Colors.purple.withOpacity(0.3)
              : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? Colors.purple
                : Colors.white.withOpacity(0.15),
          ),
        ),
        child: Text(label,
            style: TextStyle(
                color: selected ? Colors.purple[300] : Colors.white54,
                fontSize: 12,
                fontWeight:
                    selected ? FontWeight.bold : FontWeight.normal)),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.white38, size: 16),
          const SizedBox(width: 10),
          Text('$label: ',
              style: const TextStyle(color: Colors.white54, fontSize: 13)),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _monitorRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.white38, size: 14),
        const SizedBox(width: 8),
        Text('$label: ',
            style: const TextStyle(color: Colors.white38, fontSize: 12)),
        Expanded(
          child: Text(value,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Future<bool?> _showConfirmDialog(
      BuildContext context, String title, String message, Color color) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(message,
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: color),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'volunteer': return Colors.teal;
      case 'victim': return Colors.orange;
      case 'hospital': return Colors.red;
      case 'ambulance': return Colors.blue;
      case 'admin': return Colors.purple;
      default: return Colors.grey;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'resolved': return Colors.green;
      case 'responded': return Colors.blue;
      case 'active': return Colors.orange;
      case 'pending': return Colors.red;
      default: return Colors.grey;
    }
  }
}