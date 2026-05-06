import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String role; // victim, volunteer, hospital, ambulance, admin
  final String? profileImageUrl;
  final String? bloodGroup;
  final List<String>? allergies;
  final List<String>? medicalConditions;
  final List<String>? emergencyContacts;
  final String? fcmToken;
  final bool isVerified;
  final bool isActive;
  final GeoPoint? lastLocation;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.profileImageUrl,
    this.bloodGroup,
    this.allergies,
    this.medicalConditions,
    this.emergencyContacts,
    this.fcmToken,
    this.isVerified = false,
    this.isActive = true,
    this.lastLocation,
    required this.createdAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      role: map['role'] ?? 'victim',
      profileImageUrl: map['profileImageUrl'],
      bloodGroup: map['bloodGroup'],
      allergies: map['allergies'] != null
          ? List<String>.from(map['allergies'])
          : null,
      medicalConditions: map['medicalConditions'] != null
          ? List<String>.from(map['medicalConditions'])
          : null,
      emergencyContacts: map['emergencyContacts'] != null
          ? List<String>.from(map['emergencyContacts'])
          : null,
      fcmToken: map['fcmToken'],
      isVerified: map['isVerified'] ?? false,
      isActive: map['isActive'] ?? true,
      lastLocation: map['lastLocation'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'role': role,
      'profileImageUrl': profileImageUrl,
      'bloodGroup': bloodGroup,
      'allergies': allergies,
      'medicalConditions': medicalConditions,
      'emergencyContacts': emergencyContacts,
      'fcmToken': fcmToken,
      'isVerified': isVerified,
      'isActive': isActive,
      'lastLocation': lastLocation,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? name,
    String? email,
    String? phone,
    String? role,
    String? profileImageUrl,
    String? bloodGroup,
    List<String>? allergies,
    List<String>? medicalConditions,
    List<String>? emergencyContacts,
    String? fcmToken,
    bool? isVerified,
    bool? isActive,
    GeoPoint? lastLocation,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      allergies: allergies ?? this.allergies,
      medicalConditions: medicalConditions ?? this.medicalConditions,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      fcmToken: fcmToken ?? this.fcmToken,
      isVerified: isVerified ?? this.isVerified,
      isActive: isActive ?? this.isActive,
      lastLocation: lastLocation ?? this.lastLocation,
      createdAt: createdAt,
    );
  }
}
