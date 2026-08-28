import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../widgets/motorwheel_logo.dart';
import '../services/api_service.dart';

class UserDrawer extends StatelessWidget {
  final VoidCallback? onLogout;
  final ValueChanged<String>? onNavigate;

  final String? currentRoute;

  const UserDrawer({
    super.key,
    this.onLogout,
    this.onNavigate,
    this.currentRoute,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      elevation: 0,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          bottomLeft: Radius.circular(28),
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          bottomLeft: Radius.circular(28),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF07111F).withOpacity(0.96),
                  const Color(0xFF050811).withOpacity(0.98),
                ],
              ),
              border: Border(
                left: BorderSide(
                    color: Colors.white.withOpacity(0.08), width: 1.0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 30,
                  offset: const Offset(6, 0),
                ),
              ],
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // ── Header: Logo + close button ─────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const MotorWheelLogo(
                          textColor: Colors.white,
                          blueColor: Color(0xFF3B82F6),
                          fontSize: 20,
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.08)),
                            ),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── Section label ───────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Menu',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.55),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(
                      height: 1,
                      thickness: 1,
                      color: Colors.white.withOpacity(0.06)),
                  const SizedBox(height: 8),

                  // ── Menu items ──────────────────────────────
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _buildMenuItem(
                          context,
                          'SELL VEHICLE',
                          Icons.edit_rounded,
                          navigateTo: '/sell_vehicle',
                        ),
                        _buildMenuItem(
                          context,
                          'BUY VEHICLE',
                          Icons.directions_car_rounded,
                          navigateTo: '/user_home',
                        ),
                        _buildMenuItem(
                          context,
                          'MY VEHICLES',
                          Icons.list_alt_rounded,
                          navigateTo: '/my_vehicles',
                        ),
                        const SizedBox(height: 4),
                        _buildMenuItem(
                          context,
                          'LEAD VEHICLE',
                          Icons.campaign_rounded,
                          navigateTo: '/lead_vehicle',
                        ),
                        _buildMenuItem(
                          context,
                          'LEAD REGISTRY',
                          Icons.assignment_rounded,
                          navigateTo: '/lead_registry',
                        ),
                        _buildMenuItem(
                          context,
                          'CONTACT US',
                          Icons.contact_support_rounded,
                          navigateTo: '/contact_us',
                        ),
                        _buildMenuItem(
                          context,
                          'SHARE CATALOGUE',
                          Icons.reply_rounded,
                          onAction: () {
                            _closeDrawer(context);
                            final userId = ApiService.currentUserId;
                            final catalogueUrl =
                                'https://motorwheel.in/catelogue/motorwheel-user/$userId?=motorwheel_usercatelogue';
                            SharePlus.instance.share(
                              ShareParams(
                                text: catalogueUrl,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // ── Logout button ──────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: GestureDetector(
                      onTap: () async {
                        Navigator.pop(context);
                        await ApiService.logout();
                        onLogout?.call();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFEF4444).withOpacity(0.18),
                              const Color(0xFFEF4444).withOpacity(0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color:
                                  const Color(0xFFEF4444).withOpacity(0.25)),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.power_settings_new_rounded,
                                color: Color(0xFFEF4444), size: 20),
                            SizedBox(width: 12),
                            Text(
                              'LOGOUT',
                              style: TextStyle(
                                color: Color(0xFFEF4444),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                letterSpacing: 0.5,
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
      ),
    );
  }

  void _closeDrawer(BuildContext context) {
    final scaffold = Scaffold.maybeOf(context);
    if (scaffold != null) {
      scaffold.closeEndDrawer();
    } else {
      Navigator.of(context, rootNavigator: false).pop();
    }
  }

  Widget _buildMenuItem(
    BuildContext context,
    String title,
    IconData icon, {
    String? navigateTo,
    VoidCallback? onAction,
  }) {
    if (currentRoute != null && navigateTo == currentRoute) {
      return _highlightItem(
        context,
        title,
        icon,
        navigateTo: navigateTo,
        onAction: onAction,
      );
    }
    return _drawerItem(
      context,
      title,
      icon,
      navigateTo: navigateTo,
      onAction: onAction,
    );
  }

  // ── Blue highlighted item (SELL / BUY) ──────────────────────────
  Widget _highlightItem(
    BuildContext context,
    String title,
    IconData icon, {
    String? navigateTo,
    VoidCallback? onAction,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E88E5), Color(0xFF2979FF)],
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2979FF).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Icon(icon, color: Colors.white, size: 22),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        onTap: () {
          _closeDrawer(context);
          if (onAction != null) {
            onAction();
          } else if (navigateTo != null) {
            onNavigate?.call(navigateTo);
          }
        },
      ),
    );
  }

  // ── Standard drawer item ────────────────────────────────────────
  Widget _drawerItem(
    BuildContext context,
    String title,
    IconData icon, {
    String? navigateTo,
    VoidCallback? onAction,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.transparent),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Icon(icon,
            color: Colors.white.withOpacity(0.5), size: 22),
        title: Text(
          title,
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            fontWeight: FontWeight.w600,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        onTap: () {
          _closeDrawer(context);
          if (onAction != null) {
            onAction();
          } else if (navigateTo != null) {
            onNavigate?.call(navigateTo);
          }
        },
      ),
    );
  }
}
