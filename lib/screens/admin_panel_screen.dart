import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../widgets/admin_panel_cards.dart';
import '../widgets/admin_panel_drawer.dart';
import '../widgets/motorwheel_logo.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'splash_screen.dart' show kBgImageAsset;

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen>
    with TickerProviderStateMixin {
  late AnimationController _staggerCtrl;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _isLoadingSummary = true;
  String? _summaryError;
  Map<String, dynamic> _summary = {};

  @override
  void initState() {
    super.initState();
    _staggerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
    _loadSummary();
  }

  @override
  void dispose() {
    _staggerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    setState(() {
      _isLoadingSummary = true;
      _summaryError = null;
    });

    final summaryResult = await ApiService.dashboardSummary(forceRefresh: true);

    if (!mounted) return;
    setState(() {
      _isLoadingSummary = false;
      if (summaryResult.success) {
        _summary = summaryResult.data ?? {};
      } else {
        _summaryError = summaryResult.message ?? 'Failed to load dashboard data.';
      }
    });
  }

  dynamic _path(List<String> keys) {
    dynamic current = _summary;
    for (final key in keys) {
      if (current is Map<String, dynamic> && current.containsKey(key)) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current;
  }

  String _statPath(List<String> keys, {String fallback = '0'}) {
    final value = _path(keys);
    return value?.toString() ?? fallback;
  }

  int _statIntPath(List<String> keys) {
    return int.tryParse(_statPath(keys)) ?? 0;
  }

  // Animation helpers
  Animation<double> _fade(int i) {
    final s = (i * 0.08).clamp(0.0, 0.7);
    final e = (s + 0.3).clamp(0.0, 1.0);
    return CurvedAnimation(
        parent: _staggerCtrl, curve: Interval(s, e, curve: Curves.easeOut));
  }

  Animation<Offset> _slide(int i) {
    final s = (i * 0.08).clamp(0.0, 0.7);
    final e = (s + 0.3).clamp(0.0, 1.0);
    return Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
        CurvedAnimation(
            parent: _staggerCtrl,
            curve: Interval(s, e, curve: Curves.easeOutCubic)));
  }

  void _navigate(String route) {
    Navigator.pushNamed(context, route);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: _scaffoldKey,
        endDrawer: AdminPanelDrawer(
          onLogout: () {
            Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
          },
          onNavigate: (route) {
            Navigator.pushNamed(context, route);
          },
        ),
        backgroundColor: const Color(0xFF0D1B2A),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ── Background image ───────────────────────────────────
            Image.asset(
              kBgImageAsset,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),

            // ── Bottom heavy gradient ──────────────────────────────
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

            // ── Vignette ──────────────────────────────────────────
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

            // ── Screen content ────────────────────────────────────
            SafeArea(
              child: RefreshIndicator(
                onRefresh: _loadSummary,
                color: const Color(0xFF3B82F6),
                backgroundColor: const Color(0xFF11141C),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const MotorWheelLogo(fontSize: 25),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withOpacity(0.12)),
                              ),
                              child: const Icon(Icons.menu_rounded, color: Colors.white, size: 22),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Admin Panel',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 24),

                      if (_summaryError != null) _errorBanner(_summaryError!),
                      if (_summaryError != null) const SizedBox(height: 16),

                      if (_isLoadingSummary) _loadingIndicator(),

                      if (!_isLoadingSummary) ...[
                        // ── Vehicle Inventory ──────────────────────
                        _animWrap(
                          2,
                          AdminPanelCards.premiumTile(
                            title: 'VEHICLE INVENTORY',
                            value: _statPath(['vehicles', 'total']),
                            subtitle: 'Available Vehicles',
                            trend: null,
                            isUp: true,
                            icon: FontAwesomeIcons.carRear,
                            accentColor: const Color(0xFF3B82F6),
                            onTap: () => _navigate('/marketplace'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Dealers / Users ────────────────────────
                        _animWrap(
                          3,
                          AdminPanelCards.premiumTile(
                            title: 'DEALERS / USERS',
                            value: _statPath(['users', 'total']),
                            subtitle: 'Check Available Users',
                            trend: null,
                            isUp: true,
                            icon: Icons.people_rounded,
                            accentColor: const Color(0xFF3B82F6),
                            onTap: () => _navigate('/admin_users'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Messages ───────────────────────────────
                        _animWrap(
                          4,
                          AdminPanelCards.premiumTile(
                            title: 'MESSAGES',
                            value: _statPath(['messages', 'total']),
                            subtitle: 'New Message from Users',
                            trend: null,
                            isUp: true,
                            icon: Icons.mail_rounded,
                            accentColor: const Color(0xFF3B82F6),
                            showNotificationDot:
                                _statIntPath(['messages', 'total']) > 0,
                            onTap: () => _navigate('/admin_messages'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Enquiries (Call Initiated) ─────────────
                        _animWrap(
                          5,
                          AdminPanelCards.premiumTile(
                            title: 'CALLS INITIATED',
                            value: _statPath(['enquiries', 'total']),
                            subtitle: 'View Call Records',
                            trend: null,
                            isUp: true,
                            icon: Icons.phone_in_talk_rounded,
                            accentColor: const Color(0xFF3B82F6),
                            onTap: () => _navigate('/admin_enquiries'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Insurance Renewal (simplified) ─────────
                        _animWrap(
                          6,
                          AdminPanelCards.insurancePremiumTile(
                            insurance: _statPath(
                                ['renewals', 'renewalBreakdown', 'insurance']),
                            onTap: () => _navigate('/admin_insurance'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── DB Editor ─────────────────────────────
                        _animWrap(
                          7,
                          AdminPanelCards.dbEditPremiumTile(
                            onTap: () => _navigate('/admin_db_editor'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingIndicator() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
        ),
      ),
    );
  }

  Widget _errorBanner(String message) {
    const accent = Color(0xFFFF6B6B);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF11141C).withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withOpacity(0.35), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.priority_high_rounded, color: accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: _loadSummary,
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF3B82F6)),
            child: const Text('Retry', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _animWrap(int index, Widget child) {
    return FadeTransition(
      opacity: _fade(index),
      child: SlideTransition(position: _slide(index), child: child),
    );
  }
}