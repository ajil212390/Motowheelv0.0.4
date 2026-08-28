import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../screens/splash_screen.dart' show kBgImageAsset;

class AdminEnquiriesScreen extends StatefulWidget {
  const AdminEnquiriesScreen({super.key});

  @override
  State<AdminEnquiriesScreen> createState() => _AdminEnquiriesScreenState();
}

class _AdminEnquiriesScreenState extends State<AdminEnquiriesScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _calls = [];
  List<Map<String, dynamic>> _filtered = [];
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(_filter);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final res = await ApiService.getAllVehicleCalls();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (res.success) {
        _calls = res.data ?? [];
        _filtered = List.from(_calls);
      } else {
        _error = res.message ?? 'Failed to load call records.';
      }
    });
  }

  void _filter() {
    final q = _search.text.toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = List.from(_calls);
      } else {
        _filtered = _calls.where((c) {
          return c.values.any((v) => v.toString().toLowerCase().contains(q));
        }).toList();
      }
    });
  }

  String _formatDate(dynamic raw) {
    if (raw == null || raw.toString().isEmpty) return '';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final min = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour < 12 ? 'AM' : 'PM';
      return '${dt.day} ${months[dt.month - 1]} ${dt.year} $hour:$min $ampm';
    } catch (_) {
      return raw.toString();
    }
  }

  String _callDescription(Map<String, dynamic> c) {
    // The API already returns a pre-formatted notifications field
    final notification = c['notifications']?.toString();
    if (notification != null && notification.isNotEmpty) return notification;

    // Fallback: build manually if notifications field is missing
    final callerName = c['calledUserName']?.toString() ??
        c['callerName']?.toString() ??
        c['vehicleUserName']?.toString() ?? 'Unknown';
    final ownerName = c['ownerUserName']?.toString() ??
        c['ownerName']?.toString() ??
        c['vehicleOwnerName']?.toString() ?? 'Unknown';
    final vehicleTitle = c['vehicleTitle']?.toString() ??
        c['vehicle']?['vehicleTitle']?.toString() ?? 'a vehicle';
    final dateRaw = c['callDate'] ?? c['requestDate'] ?? c['createdAt'] ?? c['vehicleEntryDate'];
    final date = _formatDate(dateRaw);
    return '$callerName called $ownerName regarding $vehicleTitle${date.isNotEmpty ? ' on $date' : ''}';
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ───────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: _glassIcon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Calls Initiated',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            if (!_isLoading && _error == null)
                              Text(
                                '${_calls.length} total records',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.5),
                                  fontSize: 12,
                                ),
                              ),
                          ],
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

                // ── Search ───────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.1)),
                        ),
                        child: TextField(
                          controller: _search,
                          style: const TextStyle(color: Colors.white, fontSize: 15),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.transparent,
                            hintText: 'Search call records...',
                            hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
                            prefixIcon: Icon(Icons.search_rounded,
                                color: Colors.white.withOpacity(0.4)),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 16),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── List ─────────────────────────────────────────────
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
                          ),
                        )
                      : _error != null
                          ? _errorView()
                          : _filtered.isEmpty
                              ? _emptyView()
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: _filtered.length,
                                  itemBuilder: (ctx, i) => _callCard(_filtered[i]),
                                ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _callCard(Map<String, dynamic> c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.phone_in_talk_rounded,
                color: Color(0xFF3B82F6), size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              _callDescription(c),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 48),
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Color(0xFFEF4444))),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _load,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF3B82F6)),
            child: const Text('Retry', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _emptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.phone_missed_rounded,
              color: Colors.white.withOpacity(0.2), size: 64),
          const SizedBox(height: 16),
          Text(
            'No call records found',
            style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _glassIcon(IconData icon) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
