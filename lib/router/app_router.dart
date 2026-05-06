import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../core/constants/app_constants.dart';

// Screens
import '../screens/splash/splash_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/role_selection_screen.dart';
import '../screens/victim/victim_home_screen.dart';
import '../screens/victim/emergency_type_screen.dart';
import '../screens/victim/sos_active_screen.dart';
import '../screens/victim/emergency_history_screen.dart';
import '../screens/volunteer/volunteer_home_screen.dart';
import '../screens/volunteer/emergency_request_screen.dart';
import '../screens/hospital/hospital_home_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';

class AppRouter {
  static GoRouter router(BuildContext context) {
    return GoRouter(
      initialLocation: '/splash',
      redirect: (context, state) {
        final auth = context.read<AuthProvider>();
        final isLoggedIn = auth.isAuthenticated;
        final isLoading = auth.status == AuthStatus.unknown;

        if (isLoading) return '/splash';

        final isOnAuth = state.matchedLocation.startsWith('/auth') ||
            state.matchedLocation == '/splash';

        if (!isLoggedIn && !isOnAuth) return '/auth/login';
        if (isLoggedIn && isOnAuth) {
          return _homeRouteForRole(auth.userRole);
        }
        return null;
      },
      routes: [
        // Splash
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),

        // Auth routes
        GoRoute(
          path: '/auth/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/auth/register',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/auth/role',
          builder: (context, state) => const RoleSelectionScreen(),
        ),

        // Victim routes
        GoRoute(
          path: '/victim',
          builder: (context, state) => const VictimHomeScreen(),
          routes: [
            GoRoute(
              path: 'emergency-type',
              builder: (context, state) => const EmergencyTypeScreen(),
            ),
            GoRoute(
              path: 'sos-active/:emergencyId',
              builder: (context, state) => SOSActiveScreen(
                emergencyId: state.pathParameters['emergencyId']!,
              ),
            ),
            GoRoute(
              path: 'history',
              builder: (context, state) => const EmergencyHistoryScreen(),
            ),
          ],
        ),

        // Volunteer routes
        GoRoute(
          path: '/volunteer',
          builder: (context, state) => const VolunteerHomeScreen(),
          routes: [
            GoRoute(
              path: 'emergency/:emergencyId',
              builder: (context, state) => EmergencyRequestScreen(
                emergencyId: state.pathParameters['emergencyId']!,
              ),
            ),
          ],
        ),

        // Hospital routes
        GoRoute(
          path: '/hospital',
          builder: (context, state) => const HospitalHomeScreen(),
        ),

        // Admin routes
        GoRoute(
          path: '/admin',
          builder: (context, state) => const AdminDashboardScreen(),
        ),
      ],
    );
  }

  static String _homeRouteForRole(String? role) {
    switch (role) {
      case AppConstants.roleVolunteer:
      case AppConstants.roleAmbulance:
        return '/volunteer';
      case AppConstants.roleHospital:
        return '/hospital';
      case AppConstants.roleAdmin:
        return '/admin';
      default:
        return '/victim';
    }
  }
}
