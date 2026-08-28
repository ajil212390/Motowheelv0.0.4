import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../screens/splash_screen.dart' show kBgImageAsset;

class AdminInsuranceScreen extends StatefulWidget {
  const AdminInsuranceScreen({super.key});

  @override
  State<AdminInsuranceScreen> createState() => _AdminInsuranceScreenState();
}

enum _InsFilter { all, expired, soon }

class _AdminInsuranceScreenState extends State<AdminInsuranceScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _filtered = [];
  final TextEditingController _search = TextEditingController();
  _InsFilter _activeFilter = _InsFilter.all;

  @override
  void initState() {
    super.initState();
    _search.addListener(_applyFilters);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    final res = await ApiService.getVehicles(forceRefresh: true);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (res.success) {
        final all = res.data ?? [];
        _all = all.where((v) {
          final ins = v['vehicleInsuranceExpiryDate'];
          return ins != null && ins.toString().isNotEmpty;
        }).toList();
        _all.sort((a, b) {
          final da = _parseDate(a['vehicleInsuranceExpiryDate']);
          final db = _parseDate(b['vehicleInsuranceExpiryDate']);
          return da.compareTo(db);
        });
        _applyFilters();
      } else {
        _error = res.message ?? 'Failed to load vehicles.';
      }
    });
  }

  void _applyFilters() {
    final q = _search.text.toLowerCase();
    setState(() {
      List<Map<String, dynamic>> base;
      switch (_activeFilter) {
        case _InsFilter.expired:
          base = _all.where((v) => _isExpired(v['vehicleInsuranceExpiryDate'])).toList();
          break;
        case _InsFilter.soon:
          base = _all.where((v) => _isExpiringSoon(v['vehicleInsuranceExpiryDate'])).toList();
          break;
        case _InsFilter.all:
        default:
          base = List.from(_all);
      }
      if (q.isEmpty) {
        _filtered = base;
      } else {
        _filtered = base.where((v) {
          final title = (v['vehicleTitle'] ?? '').toString().toLowerCase();
          final brand = _brandName(v).toLowerCase();
          final model = _modelName(v).toLowerCase();
          return title.contains(q) || brand.contains(q) || model.contains(q);
        }).toList();
      }
    });
  }

  void _setFilter(_InsFilter f) {
    setState(() { _activeFilter = f; });
    _applyFilters();
  }

  DateTime _parseDate(dynamic raw) {
    if (raw == null) return DateTime(2100);
    try { return DateTime.parse(raw.toString()); } catch (_) { return DateTime(2100); }
  }

  String _formatDate(dynamic raw) {
    if (raw == null || raw.toString().isEmpty) return 'N/A';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) { return raw.toString(); }
  }

  bool _isExpired(dynamic raw) {
    try { return DateTime.parse(raw.toString()).isBefore(DateTime.now()); } catch (_) { return false; }
  }

  bool _isExpiringSoon(dynamic raw) {
    try {
      final dt = DateTime.parse(raw.toString());
      final diff = dt.difference(DateTime.now()).inDays;
      return diff >= 0 && diff <= 30;
    } catch (_) { return false; }
  }

  String _brandName(Map<String, dynamic> v) =>
      v['vehicleBrand']?['vehicleBrandName']?.toString() ??
      v['vehicleBrandName']?.toString() ?? '';

  String _modelName(Map<String, dynamic> v) =>
      v['vehicleModel']?['vehicleModelName']?.toString() ??
      v['vehicleModelName']?.toString() ?? '';

  String _vehicleTitle(Map<String, dynamic> v) {
    final title = v['vehicleTitle']?.toString() ?? '';
    if (title.isNotEmpty) return title;
    final brand = _brandName(v);
    final model = _modelName(v);
    return '$brand $model'.trim().isEmpty ? 'Vehicle' : '$brand $model'.trim();
  }

  String _insuranceNumber(Map<String, dynamic> v) =>
      v['vehicleInsuranceNumber']?.toString() ??
      v['insuranceNumber']?.toString() ?? '—';

  @override
  Widget build(BuildContext context) {
    final expiredCount = _all.where((v) => _isExpired(v['vehicleInsuranceExpiryDate'])).length;
    final soonCount = _all.where((v) => _isExpiringSoon(v['vehicleInsuranceExpiryDate'])).length;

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
                // ── Header ───────────────────────────────────────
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
                          'Insurance Renewal',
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

                // ── Tappable Filter Pills ─────────────────────────
                if (!_isLoading && _error == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        _filterPill(
                          '${_all.length}',
                          'Total',
                          const Color(0xFF3B82F6),
                          _InsFilter.all,
                        ),
                        const SizedBox(width: 10),
                        _filterPill(
                          '$expiredCount',
                          'Expired',
                          const Color(0xFFEF4444),
                          _InsFilter.expired,
                        ),
                        const SizedBox(width: 10),
                        _filterPill(
                          '$soonCount',
                          'Due Soon',
                          const Color(0xFFF59E0B),
                          _InsFilter.soon,
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),

                // ── Search ───────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _searchField(),
                ),
                const SizedBox(height: 16),

                // ── List ─────────────────────────────────────────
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
                                  itemBuilder: (ctx, i) => _vehicleCard(_filtered[i]),
                                ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterPill(String value, String label, Color color, _InsFilter filter) {
    final isActive = _activeFilter == filter;
    return Expanded(
      child: GestureDetector(
        onTap: () => _setFilter(filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: isActive ? color.withOpacity(0.22) : color.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActive ? color : color.withOpacity(0.25),
              width: isActive ? 1.8 : 1.0,
            ),
            boxShadow: isActive
                ? [BoxShadow(color: color.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))]
                : [],
          ),
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: isActive ? Colors.white.withOpacity(0.9) : Colors.white.withOpacity(0.55),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vehicleCard(Map<String, dynamic> v) {
    final insDate = v['vehicleInsuranceExpiryDate'];
    final expired = _isExpired(insDate);
    final soon = _isExpiringSoon(insDate);
    final Color statusColor = expired
        ? const Color(0xFFEF4444)
        : soon
            ? const Color(0xFFF59E0B)
            : const Color(0xFF22C55E);
    final String statusLabel = expired ? 'EXPIRED' : soon ? 'DUE SOON' : 'VALID';
    final insNumber = _insuranceNumber(v);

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
              border: Border.all(color: statusColor.withOpacity(0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.verified_user_rounded, color: statusColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _vehicleTitle(v),
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_brandName(v)} ${_modelName(v)}'.trim(),
                            style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: statusColor.withOpacity(0.35)),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: Colors.white.withOpacity(0.08)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _infoChip(Icons.calendar_today_rounded, 'Expiry: ${_formatDate(insDate)}'),
                    const SizedBox(width: 12),
                    if (insNumber != '—')
                      Expanded(
                        child: _infoChip(Icons.confirmation_number_rounded, 'Policy: $insNumber'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white.withOpacity(0.45), size: 13),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: TextStyle(color: Colors.white.withOpacity(0.70), fontSize: 12, fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _searchField() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: TextField(
            controller: _search,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.transparent,
              hintText: 'Search vehicles…',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 14),
              prefixIcon: Icon(Icons.search_rounded, color: Colors.white.withOpacity(0.5), size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
        Icon(Icons.verified_user_outlined, color: Colors.white.withOpacity(0.25), size: 48),
        const SizedBox(height: 12),
        Text('No records found', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 15)),
      ],
    ),
  );
}
