import 'dart:ui';
import 'package:flutter/material.dart';

class AdminPanelHeader extends StatelessWidget {
  final VoidCallback onMenuPressed;
  final Widget child;

  const AdminPanelHeader({
    super.key,
    required this.onMenuPressed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            GestureDetector(
              onTap: onMenuPressed,
              child: _glassIconButton(Icons.menu_rounded),
            ),
          ],
        ),
        // removed extra gap to tighten header spacing
        // reduced spacing to lift title toward the top
        _glassTabs(child),
      ],
    );
  }

  Widget _glassIconButton(IconData icon) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
              width: 40,
              height: 40,
          decoration: BoxDecoration(
            color: Color.fromRGBO(255, 255, 255, 0.04),
                borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Color.fromRGBO(255, 255, 255, 0.08)),
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.10),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  Widget _glassTabs(Widget child) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          decoration: BoxDecoration(
            color: Color.fromRGBO(255, 255, 255, 0.02),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.12),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: child,
          ),
        ),
      ),
    );
  }
}
