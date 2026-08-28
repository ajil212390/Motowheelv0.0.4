import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../widgets/motorwheel_logo.dart';
import '../services/api_service.dart';

class AdminPanelDrawer extends StatelessWidget {
  final VoidCallback? onLogout;
  final ValueChanged<String>? onNavigate;

  const AdminPanelDrawer({
    super.key,
    this.onLogout,
    this.onNavigate,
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
                left: BorderSide(color: Colors.white.withOpacity(0.08), width: 1.0),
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
                              border: Border.all(color: Colors.white.withOpacity(0.08)),
                            ),
                            child: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal:20 ),
                    child: Text(
                      'Admin Menu',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.55),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, thickness: 1, color: Colors.white.withOpacity(0.06)),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _drawerItem(context, 'DASHBOARD', Icons.speed_rounded, navigateTo: '/admin', isActive: true),
                        _drawerItem(context, 'MARKETPLACE', Icons.storefront_rounded, navigateTo: '/marketplace'),
                        _drawerItem(context, 'MESSAGES', Icons.mail_rounded, navigateTo: '/admin_messages'),
                        _drawerItem(context, 'USER LIST', Icons.people_rounded, navigateTo: '/admin_users'),
                        _drawerItem(context, 'INSURANCE LIST', Icons.description_rounded, navigateTo: '/admin_insurance'),
                        _drawerItem(context, 'VEHICLE INVENTORY', Icons.directions_car_rounded, navigateTo: '/marketplace'),
                        _drawerItem(context, 'DB EDITOR', Icons.storage_rounded, navigateTo: '/admin_db_editor'),
                        _drawerItem(context, 'SHARE MARKETPLACE', Icons.reply_rounded, onAction: () {
                          _closeDrawer(context);
                          SharePlus.instance.share(
                            ShareParams(
                              text: 'https://motorwheel.in/market-place',
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: GestureDetector(
                      onTap: () async {
                        Navigator.pop(context);
                        await ApiService.logout();
                        onLogout?.call();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFEF4444).withOpacity(0.18),
                              const Color(0xFFEF4444).withOpacity(0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.25)),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 20),
                            SizedBox(width: 12),
                            Text(
                              'Logout',
                              style: TextStyle(
                                color: Color(0xFFEF4444),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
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

  Widget _drawerItem(
    BuildContext context,
    String title,
    IconData icon, {
    bool isActive = false,
    bool isLogout = false,
    String? navigateTo,
    VoidCallback? onAction,
  }) {
    Color iconColor = Colors.white.withOpacity(0.5);
    Color textColor = Colors.white.withOpacity(0.7);
    Color bgColor = Colors.transparent;

    if (isActive) {
      iconColor = const Color(0xFF3B82F6);
      textColor = Colors.white;
      bgColor = const Color(0xFF3B82F6).withOpacity(0.15);
    } else if (isLogout) {
      iconColor = const Color(0xFFEF4444);
      textColor = const Color(0xFFEF4444);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: isActive
            ? Border.all(color: const Color(0xFF3B82F6).withOpacity(0.3))
            : Border.all(color: Colors.transparent),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Icon(icon, color: iconColor, size: 22),
        title: Text(
          title,
          style: TextStyle(
            color: textColor,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        onTap: () {
          _closeDrawer(context);
          if (onAction != null) {
            onAction();
          } else if (navigateTo != null) {
            onNavigate?.call(navigateTo!);
          }
        },
      ),
    );
  }
}
