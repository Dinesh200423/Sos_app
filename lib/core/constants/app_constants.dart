class AppConstants {
  // App Info
  static const String appName = 'SOS Assist';
  static const String appVersion = '1.0.0';

  // Geofence Radii (in kilometers)
  static const double volunteerRadiusKm = 2.0;
  static const double ambulanceRadiusKm = 3.0;
  static const double hospitalRadiusKm = 5.0;

  // Alert timing
  static const int sosAlertTimeoutSeconds = 5; // countdown before SOS fires
  static const int locationUpdateIntervalSeconds = 5;
  static const int notificationTimeoutSeconds = 30; // volunteer response timeout

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String emergenciesCollection = 'emergencies';
  static const String volunteersCollection = 'volunteers';
  static const String hospitalsCollection = 'hospitals';
  static const String ambulancesCollection = 'ambulances';
  static const String notificationsCollection = 'notifications';

  // User Roles
  static const String roleVictim = 'victim';
  static const String roleVolunteer = 'volunteer';
  static const String roleHospital = 'hospital';
  static const String roleAmbulance = 'ambulance';
  static const String roleAdmin = 'admin';

  // Emergency Types
  static const List<Map<String, String>> emergencyTypes = [
    {'id': 'accident', 'label': 'Road Accident', 'icon': '🚗'},
    {'id': 'medical', 'label': 'Medical Emergency', 'icon': '🏥'},
    {'id': 'fire', 'label': 'Fire', 'icon': '🔥'},
    {'id': 'natural', 'label': 'Natural Disaster', 'icon': '🌊'},
    {'id': 'violence', 'label': 'Violence/Threat', 'icon': '🚨'},
    {'id': 'other', 'label': 'Other Emergency', 'icon': '⚠️'},
  ];

  // Emergency Status
  static const String statusPending = 'pending';
  static const String statusActive = 'active';
  static const String statusResponded = 'responded';
  static const String statusResolved = 'resolved';
  static const String statusCancelled = 'cancelled';

  // Shared Preferences Keys
  static const String prefUserRole = 'user_role';
  static const String prefUserId = 'user_id';
  static const String prefOnboarded = 'onboarded';
  static const String prefFcmToken = 'fcm_token';

  // Google Maps
  static const double defaultZoom = 15.0;
  static const double defaultMapZoom = 14.0;

  // Haversine
  static const double earthRadiusKm = 6371.0;
}
