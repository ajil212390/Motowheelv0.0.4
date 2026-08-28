import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../screens/splash_screen.dart' show kBgImageAsset;

class UserlistScreen extends StatefulWidget {
  const UserlistScreen({super.key});

  @override
  State<UserlistScreen> createState() => _UserlistScreenState();
}

class _UserlistScreenState extends State<UserlistScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _filtered = [];
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    _search.addListener(_filter);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    final res = await ApiService.getAllUsers();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (res.success) {
        _allUsers = res.data ?? [];
        _filtered = List.from(_allUsers);
      } else {
        _error = res.message ?? 'Failed to load users.';
      }
    });
  }

  void _filter() {
    final q = _search.text.toLowerCase();
    setState(() {
      _filtered = _allUsers.where((u) {
        final name = (u['vehicleUserName'] ?? u['name'] ?? '').toString().toLowerCase();
        final phone = (u['vehicleUserPhone'] ?? u['phoneNumber'] ?? '').toString().toLowerCase();
        return name.contains(q) || phone.contains(q);
      }).toList();
    });
  }

  String _userName(Map<String, dynamic> u) =>
      u['vehicleUserName']?.toString() ??
      u['vehicleuserName']?.toString() ??
      u['name']?.toString() ?? '—';

  String _userPhone(Map<String, dynamic> u) =>
      u['vehicleuserCompanyPhone']?.toString() ??
      u['vehicleUserPhone']?.toString() ??
      u['vehicleuserPhone']?.toString() ??
      u['phoneNumber']?.toString() ?? '—';

  bool _isActive(Map<String, dynamic> u) =>
      u['vehicleUserIsDeleted'] == false ||
      u['vehicleUserIsDeleted'] == null ||
      u['isDeleted'] == false ||
      u['isDeleted'] == null;

  int _userId(Map<String, dynamic> u) {
    final raw = u['vehicleUserId'] ?? u['vehicleuserid'] ?? u['id'] ?? 0;
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw) ?? 0;
    return 0;
  }



  Future<void> _deactivateUser(Map<String, dynamic> u) async {
    final id = _userId(u);
    if (id == 0) return;
    final confirmed = await _confirmDialog(
      'Deactivate User',
      'Are you sure you want to deactivate "${_userName(u)}"?',
    );
    if (!confirmed) return;
    final res = await ApiService.updateUserDeletedStatus(id);
    if (!mounted) return;
    if (res.success) {
      _showSnack('User deactivated');
      _load();
    } else {
      _showSnack(res.message ?? 'Failed', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF22C55E),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  Future<bool> _confirmDialog(String title, String body) async {
    return await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF11141C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        content: Text(body, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm', style: TextStyle(color: Color(0xFF3B82F6), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    ) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      body: Stack(
        fit: StackFit.expand,
        children: [
         Container(color: const Color(0xFF000000)),
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: _glassIcon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Text(
                          'User List',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _load,
                        child: _glassIcon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Search bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        child: TextField(
                          controller: _search,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.transparent,
                            hintText: 'Search by name or phone…',
                            hintStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 14),
                            prefixIcon: Icon(Icons.search_rounded, color: Colors.white.withOpacity(0.5), size: 20),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Count info
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Text(
                        '${_filtered.length} user${_filtered.length == 1 ? '' : 's'}',
                        style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // No table header needed for list tiles
                const SizedBox(height: 12),

                // List
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
                        ))
                      : _error != null
                          ? _errorView()
                          : _filtered.isEmpty
                              ? _emptyView()
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: _filtered.length,
                                  itemBuilder: (ctx, i) => _userRow(_filtered[i], i),
                                ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _userRow(Map<String, dynamic> u, int index) {
    final isActive = _isActive(u);
    final isEven = index % 2 == 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isEven
            ? Colors.white.withOpacity(0.03)
            : Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.person_rounded, color: Color(0xFF3B82F6), size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _userName(u),
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _userPhone(u),
                        style: TextStyle(color: Colors.white.withOpacity(0.70), fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isActive ? const Color(0xFF22C55E).withOpacity(0.15) : Colors.red.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isActive ? 'Active' : 'Deleted',
                        style: TextStyle(
                          color: isActive ? const Color(0xFF22C55E) : Colors.red,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _actionBtn(
                      icon: Icons.person_off_rounded,
                      color: Colors.red.withOpacity(0.8),
                      tooltip: 'Deactivate',
                      onTap: () => _deactivateUser(u),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(String label, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.35)),
          ),
          child: Icon(icon, color: color, size: 15),
        ),
      ),
    );
  }

  Widget _glassIcon(IconData icon) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }

  Widget _errorView() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline_rounded, color: Colors.red.withOpacity(0.7), size: 40),
        const SizedBox(height: 12),
        Text(_error!, style: const TextStyle(color: Colors.white70, fontSize: 14), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFF3B82F6)),
          label: const Text('Retry', style: TextStyle(color: Color(0xFF3B82F6))),
        ),
      ],
    ),
  );

  Widget _emptyView() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.people_outline_rounded, color: Colors.white.withOpacity(0.25), size: 48),
        const SizedBox(height: 12),
        Text('No users found', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 15)),
      ],
    ),
  );
}