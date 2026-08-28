import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../screens/splash_screen.dart' show kBgImageAsset;

class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key});

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _all = [];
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
    final res = await ApiService.getAllMessages();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (res.success) {
        _all = res.data ?? [];
        // Sort newest first
        _all.sort((a, b) {
          final da = _parseDate(a['vehicleMessageDate'] ?? a['messageDate'] ?? '');
          final db = _parseDate(b['vehicleMessageDate'] ?? b['messageDate'] ?? '');
          return db.compareTo(da);
        });
        _filtered = List.from(_all);
      } else {
        _error = res.message ?? 'Failed to load messages.';
      }
    });
  }

  void _filter() {
    final q = _search.text.toLowerCase();
    setState(() {
      _filtered = _all.where((m) {
        final sender = _senderName(m).toLowerCase();
        final body = _msgBody(m).toLowerCase();
        return sender.contains(q) || body.contains(q);
      }).toList();
    });
  }

  DateTime _parseDate(dynamic raw) {
    if (raw == null) return DateTime(2000);
    try { return DateTime.parse(raw.toString()); } catch (_) { return DateTime(2000); }
  }

  String _senderName(Map<String, dynamic> m) =>
      m['vehicleMessageSenderName']?.toString() ??
      m['senderName']?.toString() ??
      m['vehicleUserName']?.toString() ?? 'Unknown';

  String _msgBody(Map<String, dynamic> m) =>
      m['vehicleMessageBody']?.toString() ??
      m['messageBody']?.toString() ??
      m['message']?.toString() ??
      m['vehicleMessage']?.toString() ?? '—';

  String _msgDate(Map<String, dynamic> m) {
    final raw = m['vehicleMessageDate'] ?? m['messageDate'] ?? m['createdAt'];
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $h:$min';
    } catch (_) {
      return raw.toString();
    }
  }

  String _vehicleTitle(Map<String, dynamic> m) =>
      m['vehicleTitle']?.toString() ??
      m['vehicle']?['vehicleTitle']?.toString() ?? '';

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
                          'Messages',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      if (!_isLoading)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFF3B82F6).withOpacity(0.4)),
                          ),
                          child: Text(
                            '${_all.length}',
                            style: const TextStyle(
                              color: Color(0xFF3B82F6),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: _load,
                        child: _glassIcon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Search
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
                            hintText: 'Search messages…',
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

                // Content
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
                                  itemBuilder: (ctx, i) => _messageCard(_filtered[i], i),
                                ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageCard(Map<String, dynamic> m, int index) {
    final sender = _senderName(m);
    final body = _msgBody(m);
    final date = _msgDate(m);
    final vehicle = _vehicleTitle(m);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF3B82F6).withOpacity(0.5),
                        const Color(0xFF2563EB).withOpacity(0.3),
                      ],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      sender.isNotEmpty ? sender[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              sender,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            date,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.45),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      if (vehicle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          vehicle,
                          style: TextStyle(
                            color: const Color(0xFF3B82F6).withOpacity(0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        body,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.75),
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
        Text(_error!, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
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
        Icon(Icons.mail_outline_rounded, color: Colors.white.withOpacity(0.25), size: 48),
        const SizedBox(height: 12),
        Text('No messages found', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 15)),
      ],
    ),
  );
}