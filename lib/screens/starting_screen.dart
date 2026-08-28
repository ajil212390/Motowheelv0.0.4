import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../widgets/motorwheel_logo.dart';
import 'splash_screen.dart' show kBgImageAsset;

class StartingScreen extends StatefulWidget {
  const StartingScreen({super.key});

  @override
  State<StartingScreen> createState() => _StartingScreenState();
}

class _StartingScreenState extends State<StartingScreen>
    with TickerProviderStateMixin {
  AnimationController? _mainCtrl;
  Animation<double>? _fadeAnim;
  Animation<Offset>? _slideAnim;

  // Secret triple-tap counter for admin access
  int _logoTapCount = 0;
  DateTime? _lastTapTime;

  // Dedicated animation for the "Drive More. Spend Less." headline,
  // sliding in from the right side of the screen.
  Animation<double>? _headlineFadeAnim;
  Animation<Offset>? _headlineSlideAnim;

  @override
  void initState() {
    super.initState();
    _mainCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnim = CurvedAnimation(
      parent: _mainCtrl!,
      curve: const Interval(0.25, 1.0, curve: Curves.easeIn),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _mainCtrl!,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
    ));

    // Headline animates first: slides in from the right and fades in.
    _headlineFadeAnim = CurvedAnimation(
      parent: _mainCtrl!,
      curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
    );
    _headlineSlideAnim = Tween<Offset>(
      begin: const Offset(1.2, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _mainCtrl!,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
    ));

    _mainCtrl!.forward();
  }

  @override
  void dispose() {
    _mainCtrl?.dispose();
    super.dispose();
  }

  // Secret triple-tap handler — opens admin panel
  void _onLogoTap() {
    final now = DateTime.now();
    if (_lastTapTime != null &&
        now.difference(_lastTapTime!).inMilliseconds > 800) {
      _logoTapCount = 0; // reset if taps are too far apart
    }
    _lastTapTime = now;
    _logoTapCount++;

    if (_logoTapCount >= 3) {
      _logoTapCount = 0;
      Navigator.pushNamed(context, '/admin');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D1B2A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Background bike image ──────────────────────────────────
          Image.asset(
            kBgImageAsset,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),

          // ── Bottom heavy gradient ──────────────────────────────────
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.35, 0.62, 1.0],
                colors: [
                  Colors.black.withOpacity(0.35),
                  Colors.black.withOpacity(0.05),
                  Colors.black.withOpacity(0.70),
                  Colors.black.withOpacity(0.97),
                ],
              ),
            ),
          ),

          // ── Vignette ──────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 0.95,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.45),
                ],
              ),
            ),
          ),

          // ── All UI content ────────────────────────────────────────
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // ── Logo (triple-tap → admin panel) ─────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: GestureDetector(
                    onTap: _onLogoTap,
                    child: const MotorWheelLogo(
                      textColor: Colors.white,
                      blueColor: Color(0xFF2979FF),
                      fontSize: 26,
                    ),
                  ),
                ),

                const Spacer(),

                // ── Minimal content ───────────────────────────────────────────────
                if (_fadeAnim != null && _slideAnim != null)
                  FadeTransition(
                    opacity: _fadeAnim!,
                    child: SlideTransition(
                      position: _slideAnim!,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Headline — slides in from the right
                            if (_headlineFadeAnim != null &&
                                _headlineSlideAnim != null)
                              FadeTransition(
                                opacity: _headlineFadeAnim!,
                                child: SlideTransition(
                                  position: _headlineSlideAnim!,
                                  child: const Text(
                                    'Drive More.\nSpend Less.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 40,
                                      fontWeight: FontWeight.w900,
                                      height: 1.1,
                                      letterSpacing: -1.0,
                                    ),
                                  ),
                                ),
                              )
                            else
                              const Text(
                                'Drive More.\nSpend Less.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 40,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                  letterSpacing: -1.0,
                                ),
                              ),
                            const SizedBox(height: 12),

                            Text(
                              'Buy and sell your cars with trusted dealers',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 15,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 40),

                            // Get Started button
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed: () => Navigator.pushNamed(context, '/login'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E88E5),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text('Get Started',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        )),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded, size: 18),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Create Account button
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: OutlinedButton(
                                onPressed: () => Navigator.pushNamed(context, '/register'),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: Colors.white.withOpacity(0.3),
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: const Text(
                                  'Create Account',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Sign in link
                            Center(
                              child: GestureDetector(
                                onTap: () => Navigator.pushNamed(context, '/login'),
                                child: RichText(
                                  text: TextSpan(
                                    text: 'Already a member?  ',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.50),
                                      fontSize: 14,
                                    ),
                                    children: const [
                                      TextSpan(
                                        text: 'Sign In',
                                        style: TextStyle(
                                          color: Color(0xFF90CAF9),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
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
    ));
  }

  Widget _bgFallback() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0D1B2A), Color(0xFF1565C0)],
          ),
        ),
      );
}