import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../widgets/motorwheel_logo.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

// The local background asset used across the intro/auth screens.
const String kBgImageAsset = 'assets/images/starting_bg.jpg';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _scaleAnim;
  late Animation<double> _fadeAnim;

  late AnimationController _spinCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));

    _scaleAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
        CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));

    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animCtrl, curve: Curves.easeIn));

    _animCtrl.forward();

    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();

    // Preload the background image while the splash screen is visible.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      precacheImage(
        AssetImage(kBgImageAsset),
        context,
      );
    });

    // Navigate after 100ms; if a user is already persisted, go straight to home.
    Timer(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      if (ApiService.isLoggedIn) {
        final uname = ApiService.currentUser?['vehicleUserName']?.toString() ?? '';
        if (uname == 'admin') {
          Navigator.pushReplacementNamed(context, '/admin');
        } else {
          Navigator.pushReplacementNamed(context, '/user_home');
        }
      } else {
        Navigator.pushReplacementNamed(context, '/start');
      }
    });
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _spinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: ScaleTransition(
              scale: _scaleAnim,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MotorWheelLogo(
                    textColor: Colors.white,
                    blueColor: AppTheme.primaryBlue,
                    fontSize: 42,
                  ),
                  const SizedBox(height: 48),
                  AnimatedBuilder(
                    animation: _spinCtrl,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _spinCtrl.value * 6.28319, // 2*pi
                        child: child,
                      );
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            AppTheme.primaryBlue.withOpacity(0.0),
                            AppTheme.primaryBlue.withOpacity(0.3),
                            AppTheme.primaryBlue,
                          ],
                          stops: const [0.0, 0.6, 1.0],
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}