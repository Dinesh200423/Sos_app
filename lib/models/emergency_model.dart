// ─── Emergency Model ──────────────────────────────────────────────────────────
// lib/models/emergency_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';

// ── Responder Info Model ──────────────────────────────────────────────────────
class ResponderInfo {
  final String id;
  final String name;
  final GeoPoint? location;
  final DateTime acceptedAt;

  ResponderInfo({
    required this.id,
    required this.name,
    this.location,
    required this.acceptedAt,
  });

  factory ResponderInfo.fromMap(Map<String, dynamic> map) {
    return ResponderInfo(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Unknown',
      location: map['location'] as GeoPoint?,
      acceptedAt: (map['acceptedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'location': location,
      'acceptedAt': Timestamp.fromDate(acceptedAt),
    };
  }
}

// ── Emergency Model ───────────────────────────────────────────────────────────
class EmergencyModel {
  final String id;
  final String victimId;
  final String victimName;
  final String victimPhone;
  final String? victimBloodGroup;
  final String emergencyType;
  final String status; // pending, active, responded, resolved, cancelled
  final GeoPoint location;
  final String? address;
  final List<String> notifiedResponders;

  // ── Single responder (kept for backward compatibility) ──
  final String? acceptedResponderId;
  final String? acceptedResponderName;
  final GeoPoint? responderLocation;

  // ── Multiple responders (NEW) ──
  final List<ResponderInfo> responders;
  final int maxResponders;
  final bool needMoreHelp;

  final String? notes;
  final List<String>? imageUrls;
  final DateTime createdAt;
  final DateTime? respondedAt;
  final DateTime? resolvedAt;

  EmergencyModel({
    required this.id,
    required this.victimId,
    required this.victimName,
    required this.victimPhone,
    this.victimBloodGroup,
    required this.emergencyType,
    required this.status,
    required this.location,
    this.address,
    this.notifiedResponders = const [],
    this.acceptedResponderId,
    this.acceptedResponderName,
    this.responderLocation,
    this.responders = const [],
    this.maxResponders = 3,
    this.needMoreHelp = false,
    this.notes,
    this.imageUrls,
    required this.createdAt,
    this.respondedAt,
    this.resolvedAt,
  });

  factory EmergencyModel.fromMap(Map<String, dynamic> map, String id) {
    // Parse responders list
    List<ResponderInfo> respondersList = [];
    if (map['responders'] != null) {
      final rawList = map['responders'] as List<dynamic>;
      respondersList = rawList
          .map((r) => ResponderInfo.fromMap(r as Map<String, dynamic>))
          .toList();
    }

    return EmergencyModel(
      id: id,
      victimId: map['victimId'] ?? '',
      victimName: map['victimName'] ?? '',
      victimPhone: map['victimPhone'] ?? '',
      victimBloodGroup: map['victimBloodGroup'],
      emergencyType: map['emergencyType'] ?? 'other',
      status: map['status'] ?? 'pending',
      location: map['location'] as GeoPoint,
      address: map['address'],
      notifiedResponders: map['notifiedResponders'] != null
          ? List<String>.from(map['notifiedResponders'])
          : [],
      acceptedResponderId: map['acceptedResponderId'],
      acceptedResponderName: map['acceptedResponderName'],
      responderLocation: map['responderLocation'] as GeoPoint?,
      responders: respondersList,
      maxResponders: map['maxResponders'] ?? 3,
      needMoreHelp: map['needMoreHelp'] ?? false,
      notes: map['notes'],
      imageUrls: map['imageUrls'] != null
          ? List<String>.from(map['imageUrls'])
          : null,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      respondedAt: (map['respondedAt'] as Timestamp?)?.toDate(),
      resolvedAt: (map['resolvedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'victimId': victimId,
      'victimName': victimName,
      'victimPhone': victimPhone,
      'victimBloodGroup': victimBloodGroup,
      'emergencyType': emergencyType,
      'status': status,
      'location': location,
      'address': address,
      'notifiedResponders': notifiedResponders,
      'acceptedResponderId': acceptedResponderId,
      'acceptedResponderName': acceptedResponderName,
      'responderLocation': responderLocation,
      'responders': responders.map((r) => r.toMap()).toList(),
      'maxResponders': maxResponders,
      'needMoreHelp': needMoreHelp,
      'notes': notes,
      'imageUrls': imageUrls,
      'createdAt': Timestamp.fromDate(createdAt),
      'respondedAt': respondedAt != null ? Timestamp.fromDate(respondedAt!) : null,
      'resolvedAt': resolvedAt != null ? Timestamp.fromDate(resolvedAt!) : null,
    };
  }

  EmergencyModel copyWith({
    String? status,
    GeoPoint? responderLocation,
    String? acceptedResponderId,
    String? acceptedResponderName,
    DateTime? respondedAt,
    DateTime? resolvedAt,
    List<String>? notifiedResponders,
    List<ResponderInfo>? responders,
    bool? needMoreHelp,
  }) {
    return EmergencyModel(
      id: id,
      victimId: victimId,
      victimName: victimName,
      victimPhone: victimPhone,
      victimBloodGroup: victimBloodGroup,
      emergencyType: emergencyType,
      status: status ?? this.status,
      location: location,
      address: address,
      notifiedResponders: notifiedResponders ?? this.notifiedResponders,
      acceptedResponderId: acceptedResponderId ?? this.acceptedResponderId,
      acceptedResponderName: acceptedResponderName ?? this.acceptedResponderName,
      responderLocation: responderLocation ?? this.responderLocation,
      responders: responders ?? this.responders,
      maxResponders: maxResponders,
      needMoreHelp: needMoreHelp ?? this.needMoreHelp,
      notes: notes,
      imageUrls: imageUrls,
      createdAt: createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────

  /// Check if a specific volunteer already accepted
  bool hasResponder(String uid) =>
      responders.any((r) => r.id == uid);

  /// Check if more volunteers can still join
  bool get canAcceptMore =>
      needMoreHelp && responders.length < maxResponders;

  /// Get display label for emergency type
  String get typeLabel {
    switch (emergencyType) {
      case 'accident': return 'Road Accident';
      case 'medical': return 'Medical Emergency';
      case 'fire': return 'Fire';
      case 'natural': return 'Natural Disaster';
      case 'violence': return 'Violence/Threat';
      default: return 'Other Emergency';
    }
  }

  /// Get emoji icon for emergency type
  String get typeIcon {
    switch (emergencyType) {
      case 'accident': return '🚗';
      case 'medical': return '🏥';
      case 'fire': return '🔥';
      case 'natural': return '🌊';
      case 'violence': return '🚨';
      default: return '⚠️';
    }
  }
}