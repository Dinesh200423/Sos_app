import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/auth_provider.dart';

class VolunteerHomeScreen extends StatefulWidget {
  const VolunteerHomeScreen({super.key});

  @override
  State<VolunteerHomeScreen> createState() => _VolunteerHomeScreenState();
}

class _VolunteerHomeScreenState extends State<VolunteerHomeScreen>
    with SingleTickerProviderStateMixin {

  bool _isAvailable = true;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  String? _acceptingId;
  final Set<String> _dismissedIds = {};
  final Set<String> _resolvedIds  = {};

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.025).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  bool _shouldShowToVolunteer(String emergencyType, String volunteerRole) {
    switch (emergencyType.toLowerCase()) {
      case 'fire':
        return volunteerRole == 'volunteer' || volunteerRole == 'fire_volunteer';
      case 'medical':
      case 'medical emergency':
        return volunteerRole == 'volunteer' || volunteerRole == 'ambulance';
      default:
        return true;
    }
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'fire':                  return const Color(0xFFFF5722);
      case 'medical':
      case 'medical emergency':     return const Color(0xFFE53935);
      case 'flood':                 return const Color(0xFF1565C0);
      case 'accident':              return const Color(0xFFF57F17);
      case 'natural':
      case 'natural disaster':      return const Color(0xFF2E7D32);
      default:                      return const Color(0xFF6A1B9A);
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'fire':                  return Icons.local_fire_department;
      case 'medical':
      case 'medical emergency':     return Icons.medical_services;
      case 'flood':                 return Icons.water;
      case 'accident':              return Icons.car_crash;
      case 'natural':
      case 'natural disaster':      return Icons.landslide;
      default:                      return Icons.warning_amber_rounded;
    }
  }

  String _readField(Map<String, dynamic> data, List<String> keys, String fallback) {
    for (final k in keys) {
      final v = data[k];
      if (v != null && v.toString().trim().isNotEmpty) return v.toString().trim();
    }
    return fallback;
  }

  String _timeAgo(dynamic createdAt) {
    if (createdAt is! Timestamp) return '';
    final diff = DateTime.now().difference(createdAt.toDate());
    if (diff.inSeconds < 60)  return 'Just now';
    if (diff.inMinutes < 60)  return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)    return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  /// Extracts lat/lng from ANY Firestore format:
  /// - GeoPoint field
  /// - Separate lat/lng or latitude/longitude fields
  /// - Nested map like location: { lat: ..., lng: ... }
  Map<String, double>? _extractLatLng(Map<String, dynamic> data) {
    // 1. Try GeoPoint fields
    for (final key in ['location', 'geoPoint', 'geo', 'coordinates', 'position']) {
      final v = data[key];
      if (v is GeoPoint) {
        return {'lat': v.latitude, 'lng': v.longitude};
      }
      // Nested map: { lat: x, lng: y }
      if (v is Map) {
        final lat = v['lat'] ?? v['latitude'];
        final lng = v['lng'] ?? v['longitude'];
        if (lat != null && lng != null) {
          return {
            'lat': (lat as num).toDouble(),
            'lng': (lng as num).toDouble(),
          };
        }
      }
    }

    // 2. Try flat numeric fields
    final flatLat = data['latitude'] ?? data['lat'];
    final flatLng = data['longitude'] ?? data['lng'];
    if (flatLat != null && flatLng != null) {
      return {
        'lat': (flatLat as num).toDouble(),
        'lng': (flatLng as num).toDouble(),
      };
    }

    return null;
  }

  Future<void> _openMaps(Map<String, dynamic> data, String address) async {
    final coords = _extractLatLng(data);
    Uri uri;

    if (coords != null) {
      uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=${coords['lat']},${coords['lng']}&travelmode=driving');
    } else if (address != 'Location unknown') {
      uri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}');
    } else {
      _snack('No location data available', Colors.orange);
      return;
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _snack('Could not open Maps', Colors.red);
    }
  }

  // ── Actions ──────────────────────────────────────────────────────────────────

  Future<void> _acceptEmergency(String emergencyId, String volunteerId) async {
    setState(() => _acceptingId = emergencyId);
    try {
      await FirebaseFirestore.instance
          .collection('emergencies')
          .doc(emergencyId)
          .update({
        'acceptedResponderId': volunteerId,
        'status': 'responded',
        'acceptedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) _snack('✅ Accepted! Head to location.', Colors.green);
    } catch (e) {
      if (mounted) _snack('Error: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _acceptingId = null);
    }
  }

  Future<void> _resolveEmergency(String emergencyId) async {
    setState(() => _resolvedIds.add(emergencyId));
    try {
      await FirebaseFirestore.instance
          .collection('emergencies')
          .doc(emergencyId)
          .update({
        'status': 'resolved',
        'resolvedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) _snack('✅ Marked as resolved.', Colors.green);
    } catch (e) {
      if (mounted) {
        setState(() => _resolvedIds.remove(emergencyId));
        _snack('Error: $e', Colors.red);
      }
    }
  }

  void _dismissPending(String id) => setState(() => _dismissedIds.add(id));

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16213E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().signOut();
      // If you use go_router:
      // context.go('/login');
    }
  }

  // ── Card ─────────────────────────────────────────────────────────────────────

  Widget _buildCard({
    required QueryDocumentSnapshot doc,
    required bool isMyActive,
    required String volunteerId,
  }) {
    final data        = doc.data() as Map<String, dynamic>;
    final type        = _readField(data, ['emergencyType', 'type', 'category'], 'Unknown');
    final description = _readField(data, ['description', 'details', 'notes', 'message'], '—');
    final address     = _readField(data, ['address', 'location', 'locationAddress', 'place'], 'Location unknown');
    final typeColor   = _getTypeColor(type);
    final typeIcon    = _getTypeIcon(type);
    final timeAgo     = _timeAgo(data['createdAt'] ?? data['timestamp'] ?? data['time']);
    final hasLocation = _extractLatLng(data) != null || address != 'Location unknown';

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (ctx, child) => Transform.scale(
        scale: !isMyActive ? _pulseAnimation.value : 1.0,
        child: child,
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF16213E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isMyActive
                ? Colors.greenAccent.withOpacity(0.55)
                : typeColor.withOpacity(0.65),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (isMyActive ? Colors.greenAccent : typeColor).withOpacity(0.12),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // ── Header ──
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(typeIcon, color: typeColor, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          type.toUpperCase(),
                          style: TextStyle(
                            color: typeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            letterSpacing: 0.8,
                          ),
                        ),
                        if (timeAgo.isNotEmpty)
                          Text(timeAgo,
                              style: const TextStyle(
                                  color: Colors.white54, fontSize: 11)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: isMyActive
                          ? Colors.greenAccent.withOpacity(0.15)
                          : Colors.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isMyActive ? '🟢 ACTIVE' : '🔴 NEW',
                      style: TextStyle(
                        color: isMyActive ? Colors.greenAccent : Colors.orange,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (!isMyActive) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _dismissPending(doc.id),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.white12,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white54, size: 15),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 10),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 10),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Colors.white38, size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(description,
                        style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ),
                ],
              ),
              const SizedBox(height: 7),

              Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.redAccent, size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(address,
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // ── Buttons ──
              if (isMyActive)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: hasLocation
                            ? () => _openMaps(data, address)
                            : null,
                        icon: const Icon(Icons.navigation, size: 15),
                        label: const Text('Navigate'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blueAccent,
                          side: BorderSide(
                              color: hasLocation
                                  ? Colors.blueAccent
                                  : Colors.white24),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _resolveEmergency(doc.id),
                        icon: const Icon(Icons.check_circle, size: 15),
                        label: const Text('Resolve'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.greenAccent,
                          foregroundColor: Colors.black87,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _acceptingId == doc.id
                        ? null
                        : () => _acceptEmergency(doc.id, volunteerId),
                    icon: _acceptingId == doc.id
                        ? const SizedBox(
                            width: 15, height: 15,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.volunteer_activism, size: 17),
                    label: Text(
                      _acceptingId == doc.id ? 'Accepting...' : 'ACCEPT & RESPOND',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: typeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth          = context.read<AuthProvider>();
    final volunteerId   = auth.user?.uid ?? '';
    final volunteerRole = auth.user?.role ?? 'volunteer';

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        elevation: 0,
        title: const Text('🆘 Volunteer Dashboard',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        actions: [
          // ── Available toggle ──
          Row(
            children: [
              Text(
                _isAvailable ? 'Available' : 'Off Duty',
                style: TextStyle(
                  color: _isAvailable ? Colors.greenAccent : Colors.redAccent,
                  fontSize: 12,
                ),
              ),
              Switch(
                value: _isAvailable,
                onChanged: (v) => setState(() => _isAvailable = v),
                activeColor: Colors.greenAccent,
              ),
            ],
          ),
          // ── Logout button ──
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: () => _logout(context),
          ),
          const SizedBox(width: 4),
        ],
      ),

      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('emergencies')
            .orderBy('createdAt', descending: true)
            .snapshots(),

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.blueAccent));
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Error: ${snapshot.error}',
                  style: const TextStyle(color: Colors.redAccent)),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          final myActive = docs.where((d) {
            if (_resolvedIds.contains(d.id)) return false;
            final data       = d.data() as Map<String, dynamic>;
            final acceptedBy = data['acceptedResponderId'];
            final status     = (data['status'] ?? '').toString().toLowerCase();
            return acceptedBy == volunteerId &&
                status != 'resolved' &&
                status != 'cancelled';
          }).toList();

          final pending = docs.where((d) {
            if (_dismissedIds.contains(d.id)) return false;
            if (_resolvedIds.contains(d.id))  return false;
            final data          = d.data() as Map<String, dynamic>;
            final acceptedBy    = (data['acceptedResponderId'] ?? '').toString().trim();
            final status        = (data['status'] ?? '').toString().toLowerCase();
            final emergencyType = (data['emergencyType'] ?? data['type'] ?? '').toString();
            return acceptedBy.isEmpty &&
                ['pending', 'active'].contains(status) &&
                _shouldShowToVolunteer(emergencyType, volunteerRole);
          }).toList();

          if (myActive.isEmpty && pending.isEmpty) return _buildEmptyState();

          return ListView(
            padding: const EdgeInsets.only(top: 10, bottom: 30),
            children: [
              if (pending.isNotEmpty) ...[
                _sectionHeader('🔴 Incoming Alerts', Colors.orangeAccent,
                    '${pending.length} new'),
                ...pending.map((doc) => _buildCard(
                      doc: doc, isMyActive: false, volunteerId: volunteerId)),
                const SizedBox(height: 6),
              ],
              if (myActive.isNotEmpty) ...[
                _sectionHeader('🟢 My Active Response', Colors.greenAccent,
                    '${myActive.length} ongoing'),
                ...myActive.map((doc) => _buildCard(
                      doc: doc, isMyActive: true, volunteerId: volunteerId)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _sectionHeader(String title, Color color, String badge) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          Text(title,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  letterSpacing: 0.4)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(badge,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline,
              color: Colors.greenAccent.withOpacity(0.4), size: 70),
          const SizedBox(height: 16),
          const Text('All Clear!',
              style: TextStyle(
                  color: Colors.white70,
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('No active emergencies right now.\nStay ready!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 13)),
        ],
      ),
    );
  }
}