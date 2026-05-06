import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String _selectedRole = AppConstants.roleVictim;

  final List<Map<String, dynamic>> _roles = [
    {
      'value': AppConstants.roleVictim,
      'label': 'General User',
      'desc': 'Send SOS alerts in emergency',
      'icon': Icons.person,
      'color': AppColors.primary,
    },
    {
      'value': AppConstants.roleVolunteer,
      'label': 'Volunteer',
      'desc': 'Provide first aid assistance',
      'icon': Icons.volunteer_activism,
      'color': AppColors.safeGreen,
    },
    {
      'value': AppConstants.roleHospital,
      'label': 'Hospital / Clinic',
      'desc': 'Receive patient alerts',
      'icon': Icons.local_hospital,
      'color': AppColors.primary,
    },
    {
      'value': AppConstants.roleAmbulance,
      'label': 'Ambulance',
      'desc': 'Emergency transport service',
      'icon': Icons.emergency,
      'color': AppColors.sosRed,
    },
  ];

  void _confirm() {
    final auth = context.read<AuthProvider>();
    switch (_selectedRole) {
      case AppConstants.roleVolunteer:
      case AppConstants.roleAmbulance:
        context.go('/volunteer');
        break;
      case AppConstants.roleHospital:
        context.go('/hospital');
        break;
      case AppConstants.roleAdmin:
        context.go('/admin');
        break;
      default:
        context.go('/victim');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.backgroundGradient,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),

                // Header
                const Text(
                  'Select Your Role',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose how you will use SOS Assist',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 40),

                // Role Cards
                Expanded(
                  child: ListView.builder(
                    itemCount: _roles.length,
                    itemBuilder: (context, index) {
                      final role = _roles[index];
                      final isSelected = _selectedRole == role['value'];

                      return GestureDetector(
                        onTap: () => setState(
                          () => _selectedRole = role['value'],
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white
                                : Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? role['color'] as Color
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Row(
                            children: [
                              // Icon
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? (role['color'] as Color)
                                          .withOpacity(0.15)
                                      : Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  role['icon'] as IconData,
                                  color: isSelected
                                      ? role['color'] as Color
                                      : Colors.white,
                                  size: 28,
                                ),
                              ),

                              const SizedBox(width: 16),

                              // Text
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      role['label'] as String,
                                      style: TextStyle(
                                        color: isSelected
                                            ? AppColors.textPrimary
                                            : Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      role['desc'] as String,
                                      style: TextStyle(
                                        color: isSelected
                                            ? AppColors.textSecondary
                                            : Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Check mark
                              if (isSelected)
                                Icon(
                                  Icons.check_circle,
                                  color: role['color'] as Color,
                                  size: 24,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Confirm Button
                ElevatedButton(
                  onPressed: _confirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}