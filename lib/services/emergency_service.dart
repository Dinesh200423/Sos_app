// ─── Emergency Service ────────────────────────────────────────────────────────
// lib/services/emergency_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/emergency_model.dart';
import '../models/user_model.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/haversine_util.dart';
import 'notification_service.dart';

class EmergencyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();
  final _uuid = const Uuid();

  // ─── Create SOS Alert ────────────────────────────────────────────

  Future<EmergencyModel> createSOS({
    required UserModel victim,
    required GeoPoint location,
    required String emergencyType,
    String? address,
    String? notes,
  }) async {
    final emergencyId = _uuid.v4();

    final emergency = EmergencyModel(
      id: emergencyId,
      victimId: victim.uid,
      victimName: victim.name,
      victimPhone: victim.phone,
      victimBloodGroup: victim.bloodGroup,
      emergencyType: emergencyType,
      status: AppConstants.statusPending,
      location: location,
      address: address,
      createdAt: DateTime.now(),
      responders: [],
      maxResponders: 3,
      needMoreHelp: false,
    );

    await _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId)
        .set(emergency.toMap());

    print('✅ Emergency saved: $emergencyId');

    await _notifyNearbyResponders(emergency);

    return emergency;
  }

  // ─── Notify Nearby Responders ────────────────────────────────────

  Future<void> _notifyNearbyResponders(EmergencyModel emergency) async {
    print('🔄 Finding nearby responders...');

    try {
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .where('role', whereIn: [
            AppConstants.roleVolunteer,
            AppConstants.roleAmbulance,
            AppConstants.roleHospital,
          ])
          .where('isActive', isEqualTo: true)
          .get();

      print('Found ${snapshot.docs.length} responders');

      List<String> notifiedIds = [];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final fcmToken = data['fcmToken'] as String?;
        final name = data['name'] as String? ?? 'Unknown';
        final role = data['role'] as String? ?? '';

        if (fcmToken == null || fcmToken.isEmpty) continue;

        final sent = await _notificationService.sendSOSNotification(
          responderToken: fcmToken,
          emergencyId: emergency.id,
          emergencyType: emergency.emergencyType,
          victimName: emergency.victimName,
          address: emergency.address ?? 'Location shared',
        );

        if (sent) {
          notifiedIds.add(doc.id);
          print('✅ Notified: $name ($role)');
        }
      }

      print('✅ Total notified: ${notifiedIds.length}');

      await _firestore
          .collection(AppConstants.emergenciesCollection)
          .doc(emergency.id)
          .update({
        'notifiedResponders': notifiedIds,
        'status': notifiedIds.isNotEmpty
            ? AppConstants.statusActive
            : AppConstants.statusPending,
      });
    } catch (e) {
      print('❌ notifyNearbyResponders error: $e');
    }
  }

  // ─── Accept Emergency (Multiple Volunteers) ───────────────────────

  Future<void> acceptEmergency({
    required String emergencyId,
    required String responderId,
    required String responderName,
    required GeoPoint responderLocation,
  }) async {
    final docRef = _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId);

    final doc = await docRef.get();
    if (!doc.exists) return;

    final data = doc.data()!;
    final emergency = EmergencyModel.fromMap(data, emergencyId);

    // Check if this volunteer already accepted
    if (emergency.hasResponder(responderId)) {
      print('⚠️ Volunteer already accepted this emergency');
      return;
    }

    // Build new responder entry
    final newResponder = ResponderInfo(
      id: responderId,
      name: responderName,
      location: responderLocation,
      acceptedAt: DateTime.now(),
    );

    // Add to responders list
    final updatedResponders = [...emergency.responders, newResponder];

    // Update Firestore
    await docRef.update({
      // Keep backward compatible fields for existing screens
      'acceptedResponderId': responderId,
      'acceptedResponderName': responderName,
      'responderLocation': responderLocation,
      'respondedAt': Timestamp.fromDate(DateTime.now()),
      'status': AppConstants.statusResponded,

      // New multiple responders fields
      'responders': updatedResponders.map((r) => r.toMap()).toList(),
    });

    print('✅ Volunteer $responderName accepted. '
        'Total responders: ${updatedResponders.length}');
  }

  // ─── Request More Help ────────────────────────────────────────────

  Future<void> requestMoreHelp(String emergencyId) async {
    await _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId)
        .update({
      'needMoreHelp': true,
      // Reopen to responded status so more volunteers can see & accept
      'status': AppConstants.statusResponded,
    });
    print('✅ More help requested for $emergencyId');
  }

  Future<void> cancelMoreHelp(String emergencyId) async {
    await _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId)
        .update({'needMoreHelp': false});
  }

  // ─── Update Responder Location ────────────────────────────────────

  Future<void> updateResponderLocation({
    required String emergencyId,
    required String responderId,
    required GeoPoint location,
  }) async {
    final docRef = _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId);

    final doc = await docRef.get();
    if (!doc.exists) return;

    final data = doc.data()!;
    final emergency = EmergencyModel.fromMap(data, emergencyId);

    // Update location for this specific responder in the list
    final updatedResponders = emergency.responders.map((r) {
      if (r.id == responderId) {
        return ResponderInfo(
          id: r.id,
          name: r.name,
          location: location,
          acceptedAt: r.acceptedAt,
        );
      }
      return r;
    }).toList();

    await docRef.update({
      'responders': updatedResponders.map((r) => r.toMap()).toList(),
      // Also update legacy field for backward compatibility
      'responderLocation': location,
      'responderLastUpdated': FieldValue.serverTimestamp(),
    });
  }

  // ─── Resolve Emergency ────────────────────────────────────────────

  Future<void> resolveEmergency(String emergencyId) async {
    await _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId)
        .update({
      'status': AppConstants.statusResolved,
      'resolvedAt': Timestamp.fromDate(DateTime.now()),
      'needMoreHelp': false,
    });
  }

  Future<void> cancelEmergency(String emergencyId) async {
    await _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId)
        .update({'status': AppConstants.statusCancelled});
  }

  // ─── Real-time Streams ───────────────────────────────────────────

  Stream<EmergencyModel?> watchEmergency(String emergencyId) {
    return _firestore
        .collection(AppConstants.emergenciesCollection)
        .doc(emergencyId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      return EmergencyModel.fromMap(doc.data()!, doc.id);
    });
  }

  Stream<List<EmergencyModel>> watchActiveEmergencies() {
    return _firestore
        .collection(AppConstants.emergenciesCollection)
        .where('status', whereIn: [
          AppConstants.statusPending,
          AppConstants.statusActive,
          AppConstants.statusResponded,
        ])
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EmergencyModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<EmergencyModel>> watchVictimEmergencies(String victimId) {
    return _firestore
        .collection(AppConstants.emergenciesCollection)
        .where('victimId', isEqualTo: victimId)
        .orderBy('createdAt', descending: true)
        .limit(10)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EmergencyModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // ─── Admin Stats ─────────────────────────────────────────────────

  Future<Map<String, int>> getEmergencyStats() async {
    final snapshot = await _firestore
        .collection(AppConstants.emergenciesCollection)
        .get();

    int total = 0, resolved = 0, pending = 0, active = 0;
    for (final doc in snapshot.docs) {
      total++;
      final status = doc.data()['status'] as String;
      if (status == AppConstants.statusResolved) resolved++;
      else if (status == AppConstants.statusPending) pending++;
      else active++;
    }

    return {
      'total': total,
      'resolved': resolved,
      'pending': pending,
      'active': active,
    };
  }
}