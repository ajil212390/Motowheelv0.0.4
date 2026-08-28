import 'package:flutter/material.dart';
import 'screens/splash_screen.dart';
import 'services/api_service.dart';
import 'screens/user_home_screen.dart';
import 'screens/my_vehicle_screen.dart';
import 'screens/login_screen.dart';
import 'screens/reset_password_screen.dart';
import 'screens/register_screen.dart';
import 'screens/starting_screen.dart';
import 'screens/admin_panel_screen.dart';
import 'screens/marketplace_screen.dart';
import 'theme/app_theme.dart';
import 'screens/messages_screen.dart';
import 'screens/userlist_screen.dart';
import 'screens/sellvehicle_screen.dart';
import 'screens/admin_enquiries_screen.dart';
import 'screens/admin_insurance_screen.dart';
import 'screens/admin_db_editor_screen.dart';
import 'screens/contact_us_screen.dart';
import 'screens/lead_vehicle_screen.dart';
import 'screens/lead_registry_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.init();
  runApp(const MyApp());
}

/// A smooth fade + slight upward slide transition (like iOS/macOS).
PageRouteBuilder<T> _smoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 500),
    reverseTransitionDuration: const Duration(milliseconds: 400),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      // Fade
      final fade = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);

      // Slight slide up (child comes from slightly below)
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.06),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));

      // Outgoing screen fades out softly
      final fadeOut = Tween<double>(begin: 1.0, end: 0.85).animate(
        CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeIn),
      );

      return FadeTransition(
        opacity: fadeOut,
        child: FadeTransition(
          opacity: fade,
          child: SlideTransition(position: slide, child: child),
        ),
      );
    },
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MotorWheel',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/':
            return _smoothRoute(const SplashScreen());
          case '/start':
            return _smoothRoute(const StartingScreen());
          case '/login':
            return _smoothRoute(const LoginScreen());
          case '/reset_password':
            return _smoothRoute(const ResetPasswordScreen());
          case '/register':
            return _smoothRoute(const RegisterScreen());
          case '/admin':
            return _smoothRoute(const AdminPanelScreen());
          case '/marketplace':
            return _smoothRoute(const MarketplaceScreen());
          case '/admin_messages':
            return _smoothRoute(const MessageScreen());
          case '/admin_users':
            return _smoothRoute(const UserlistScreen());
          case '/admin_enquiries':
            return _smoothRoute(const AdminEnquiriesScreen());
          case '/admin_insurance':
            return _smoothRoute(const AdminInsuranceScreen());
          case '/admin_db_editor':
            return _smoothRoute(const AdminDbEditorScreen());
          case '/user_home':
            return _smoothRoute(const UserHomeScreen());
          case '/my_vehicles':
            return _smoothRoute(const MyVehicleScreen());
          case '/sell_vehicle':
            return _smoothRoute(const SellVehicleScreen());
          case '/lead_vehicle':
            return _smoothRoute(const LeadVehicleScreen());
          case '/lead_registry':
            return _smoothRoute(const LeadRegistryScreen());
          case '/contact_us':
            return _smoothRoute(const ContactUsScreen());
          default:
            return _smoothRoute(const SplashScreen());
        }
      },
    );
  }
}
