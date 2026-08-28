import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import 'package:shimmer/shimmer.dart';

// ── Colour tokens ──────────────────────────────────────────────────────────
const _bg = Colors.black;
const _surface = Color(0xFF0D1117);
const _card = Color(0xFF111827);
const _cardBorder = Color(0xFF1F2937);
const _accentBlue = Color(0xFF3B82F6);
const _accentBlueDark = Color(0xFF1D4ED8);
const _accentGreen = Color(0xFF10B981);
const _accentOrange = Color(0xFFF59E0B);
const _accentRed = Color(0xFFEF4444);
const _accentPurple = Color(0xFF8B5CF6);
const _textPrimary = Color(0xFFE2E8F0);
const _textSecondary = Color(0xFF94A3B8);
const _textMuted = Color(0xFF64748B);

class LeadRegistryScreen extends StatefulWidget {
  const LeadRegistryScreen({super.key});

  @override
  State<LeadRegistryScreen> createState() => _LeadRegistryScreenState();
}

class _LeadRegistryScreenState extends State<LeadRegistryScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();


  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _followups = [];
  String _tab = 'New';
  final Set<int> _expandedLeadIds = {};

  // Tab labels (order matters)
  static const _tabs = ['New', 'Today', 'Overdue', 'Upcoming', 'Closed'];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_filter);
    _loadDashboard();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Data loading ──────────────────────────────────────────────────────────

  Future<void> _loadDashboard() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final result = await ApiService.getLeadDashboard(
      userId: ApiService.currentUserId,
    );

    if (!mounted) return;

    if (!result.success || result.data == null) {
      setState(() {
        _isLoading = false;
        _error = result.message ?? 'Unable to load lead registry.';
      });
      return;
    }

    final data = result.data!;
    final rawLeads = data['leads'];
    final rawFollowups = data['followups'];

    setState(() {
      _leads = rawLeads is List
          ? rawLeads.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      _followups = rawFollowups is List
          ? rawFollowups.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      _isLoading = false;
      _error = null;
    });
  }

  void _filter() => setState(() {});

  // ── Item computation ──────────────────────────────────────────────────────

  List<_LeadCardItem> get _allItems => _buildLeadCards();

  List<_LeadCardItem> get _visibleItems {
    final query = _searchController.text.toLowerCase().trim();
    final items = _allItems.where((item) {
      if (query.isEmpty) return true;
      final haystack = [
        item.leadName,
        item.phone,
        item.enquiryMessage,
        item.leadStatus,
        item.followupStatus,
        item.followupNotes,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();

    switch (_tab) {
      case 'Today':
        return items.where((i) => i.bucket == 'Today').toList();
      case 'Upcoming':
        return items.where((i) => i.bucket == 'Upcoming').toList();
      case 'Overdue':
        return items.where((i) => i.bucket == 'Overdue').toList();
      case 'Closed':
        return items.where((i) => i.bucket == 'Closed').toList();
      case 'New':
      default:
        return items.where((i) => i.bucket == 'New Lead').toList();
    }
  }

  int _countForBucket(String bucket) {
    final mapped = {
      'New': 'New Lead',
      'Today': 'Today',
      'Upcoming': 'Upcoming',
      'Overdue': 'Overdue',
      'Closed': 'Closed',
    };
    return _allItems.where((i) => i.bucket == (mapped[bucket] ?? bucket)).length;
  }

  List<_LeadCardItem> _buildLeadCards() {
    final leadIndex = <int, Map<String, dynamic>>{};
    for (final lead in _leads) {
      final leadId = _toInt(lead['vehicleEnquiryId']);
      if (leadId > 0) leadIndex[leadId] = lead;
    }

    final latestFollowups = <int, Map<String, dynamic>>{};
    for (final followup in _followups) {
      final enquiryId = _toInt(followup['vehicleEnquiryFollowpEnquiryId']);
      if (enquiryId <= 0) continue;
      final currentDate = _parseDateTime(followup['followupDate']);
      final existing = latestFollowups[enquiryId];
      final existingDate = _parseDateTime(existing?['followupDate']);
      final shouldReplace = existing == null ||
          (currentDate != null &&
              (existingDate == null || currentDate.isAfter(existingDate)));
      if (shouldReplace) latestFollowups[enquiryId] = followup;
    }

    final list = <_LeadCardItem>[];

    for (final lead in _leads) {
      final leadId = _toInt(lead['vehicleEnquiryId']);
      final followup = latestFollowups[leadId];
      list.add(_LeadCardItem(
        lead: lead,
        followup: followup,
        bucket: _bucketForLead(lead, followup),
      ));
    }

    for (final followup in _followups) {
      final enquiryId = _toInt(followup['vehicleEnquiryFollowpEnquiryId']);
      if (leadIndex.containsKey(enquiryId)) continue;
      final lead = <String, dynamic>{
        'vehicleEnquiryId': enquiryId,
        'enquirerName': followup['customerName'] ?? '',
        'phone': followup['customerPhone'] ?? '',
        'vehicleEnquiryMessage':
            followup['enquiryNotes'] ?? '',
        'enquiryDate': followup['followupDate'] ??
            DateTime.now().toIso8601String(),
        'vehicleEnquiryStatus': followup['status'] ?? 'Interested',
        'leadType': _leadTypeFromStatus(followup['status']),
      };
      list.add(_LeadCardItem(
        lead: lead,
        followup: followup,
        bucket: _bucketForLead(lead, followup),
      ));
    }

    return list;
  }

  String _bucketForLead(
      Map<String, dynamic> lead, Map<String, dynamic>? followup) {
    final status =
        (lead['vehicleEnquiryStatus'] ?? '').toString().toLowerCase();
    final leadType = (lead['leadType'] ?? '').toString().toLowerCase();
    final hasNoLeadStatus =
        status.isEmpty && leadType.isEmpty && followup == null;
    if (status.contains('new') ||
        leadType.contains('new lead') ||
        leadType.contains('newlead') ||
        hasNoLeadStatus) {
      return 'New Lead';
    }

    final followupStatus =
        (followup?['status'] ?? '').toString().toLowerCase();
    final followupCategory =
        (followup?['followupCategory'] ?? '').toString().toLowerCase();
    if (followupCategory == 'closed' ||
        followupStatus.contains('deal closed') ||
        followupStatus.contains('deal lost') ||
        followupStatus.contains('not interested')) {
      return 'Closed';
    }

    final nextDate = _parseDateTime(followup?['nextFollowupDate']);
    if (nextDate == null) return 'Closed';

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final nextDateOnly =
        DateTime(nextDate.year, nextDate.month, nextDate.day);

    if (nextDateOnly.isBefore(todayDate)) return 'Overdue';
    if (nextDateOnly.isAtSameMomentAs(todayDate)) return 'Today';
    return 'Upcoming';
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final visibleItems = _visibleItems;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header ─────────────────────────────────────────
              _buildHeader(),

              // ── Stats Row removed per request ─────────────────

              // ── Search ─────────────────────────────────────────
              _buildSearch(),

              // ── Tabs ───────────────────────────────────────────
              _buildTabs(),

              const SizedBox(height: 8),

              // ── Body ───────────────────────────────────────────
              Expanded(
                child: _isLoading
                    ? _buildSkeletonList()
                    : _error != null
                        ? _buildError()
                        : visibleItems.isEmpty
                            ? _buildEmpty()
                            : _buildLeadList(visibleItems),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: [
          _glassButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lead Registry',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'Manage & track all your enquiries',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          _glassButton(
            icon: Icons.refresh_rounded,
            onTap: _loadDashboard,
          ),
        ],
      ),
    );
  }



  // ── Search ────────────────────────────────────────────────────────────────

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: _textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search leads by name, phone, status…',
                hintStyle: TextStyle(color: _textMuted, fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded,
                    color: _textMuted, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon:
                            Icon(Icons.close_rounded, color: _textMuted, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          FocusScope.of(context).unfocus();
                        },
                      )
                    : null,
                border: InputBorder.none,
                filled: true,
                fillColor: Colors.transparent,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  Widget _buildTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: _tabs.map((t) => _tabChip(t)).toList(),
        ),
      ),
    );
  }

  Widget _tabChip(String title) {
    final active = _tab == title;
    final count = _countForBucket(title);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _tab = title),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: active ? _accentBlue.withOpacity(0.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: active ? _accentBlue.withOpacity(0.4) : Colors.white.withOpacity(0.42),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: active ? Colors.white : Colors.white70,
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: active ? _accentBlue : Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }


  // ── Lead List ─────────────────────────────────────────────────────────────

  Widget _buildLeadList(List<_LeadCardItem> items) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      physics: const BouncingScrollPhysics(),
      itemCount: items.length,
      itemBuilder: (context, index) => _leadCard(items[index]),
    );
  }

  Widget _leadCard(_LeadCardItem item) {
    final isExpanded = _expandedLeadIds.contains(item.enquiryId);
    final statusColor = _statusColor(item.bucket);
    final initials = item.leadName.isNotEmpty
        ? item.leadName.trim().split(' ').take(2).map((w) => w[0]).join().toUpperCase()
        : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              color: const Color.fromRGBO(255, 255, 255, 0.03),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.4)),
            ),
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Top row: avatar + name + date + delete
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Avatar
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.4)),
                        ),
                        child: Center(
                          child: Text(
                            initials,
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Name + phone
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.leadName.isEmpty ? 'Unknown' : item.leadName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(Icons.phone_rounded,
                                    color: _accentBlue, size: 13),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.phone.isEmpty ? 'No phone' : item.phone,
                                    style: const TextStyle(
                                      color: _textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Date + delete
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (item.enquiryId > 0)
                            GestureDetector(
                              onTap: () => _confirmDeleteEnquiry(item),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.4)),
                                ),
                                child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: _textMuted,
                                    size: 16),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            _formatDayDate(item.leadDate),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // ── Status badges row
                  Row(
                    children: [
                      _badge(item.bucket == 'New Lead' ? 'New Lead' : item.bucket,
                          statusColor),
                      if (item.followupStatus.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _badge(item.followupStatus,
                            _followupStatusColor(item.followupStatus)),
                      ],
                    ],
                  ),

                  const SizedBox(height: 10),

                  // ── Enquiry message
                  if (item.enquiryMessage.isNotEmpty) ...[
                    Text(
                      item.enquiryMessage,
                      maxLines: isExpanded ? null : 2,
                      overflow: isExpanded
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    if (item.enquiryMessage.length > 80) ...[
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isExpanded) {
                              _expandedLeadIds.remove(item.enquiryId);
                            } else {
                              _expandedLeadIds.add(item.enquiryId);
                            }
                          });
                        },
                        child: Text(
                          isExpanded ? 'Show less' : 'Show more',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                  ],

                  // ── Next follow-up hint
                  if (item.followup?['nextFollowupDate'] != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.white.withOpacity(0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.calendar_today_rounded,
                              color: Colors.white70, size: 13),
                          const SizedBox(width: 6),
                          Text(
                            'Next: ${_formatDayDate(_parseDateTime(item.followup!['nextFollowupDate']))}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // ── Action row
                  Row(
                    children: [
                      // Call button
                      if (item.phone.isNotEmpty) ...[
                        _circleActionBtn(
                          icon: Icons.call_rounded,
                          color: Colors.white,
                          onTap: () => _launchPhoneCall(item.phone),
                        ),
                        const SizedBox(width: 8),
                      ],
                      // Follow-up button
                      Expanded(
                        child: _primaryBtn(
                          label: 'Follow Up',
                          icon: Icons.add_task_rounded,
                          color: _accentBlue,
                          onTap: () => _openFollowUpDialog(item),
                        ),
                      ),
                      if (!item.isNewLead) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: _primaryBtn(
                            label: 'History',
                            icon: Icons.history_rounded,
                            color: Colors.white,
                            onTap: () => _showHistory(item),
                          ),
                        ),
                      ],
                    ],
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

  // ── Helper widgets ────────────────────────────────────────────────────────

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _circleActionBtn({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.4)),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _primaryBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color.withOpacity(0.8), size: 15),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color.withOpacity(0.9),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Icon(icon, color: _textPrimary, size: 20),
          ),
        ),
      ),
    );
  }

  // ── Skeleton loading ──────────────────────────────────────────────────────

  Widget _buildSkeletonList() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Shimmer.fromColors(
        key: const ValueKey('lead-registry-loading'),
        period: const Duration(milliseconds: 700),
        baseColor: const Color(0xFF1F222A),
        highlightColor: const Color(0xFF2E3239),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 5,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Empty / error states ──────────────────────────────────────────────────

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: _accentBlue.withOpacity(0.08),
              shape: BoxShape.circle,
              border: Border.all(color: _accentBlue.withOpacity(0.2)),
            ),
            child: const Icon(Icons.inbox_rounded,
                color: _accentBlue, size: 36),
          ),
          const SizedBox(height: 16),
          Text(
            _searchController.text.isNotEmpty
                ? 'No results found'
                : 'No leads in this category',
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchController.text.isNotEmpty
                ? 'Try adjusting your search'
                : 'Switch tabs to see other leads',
            style: const TextStyle(color: _textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _accentRed.withOpacity(0.08),
                shape: BoxShape.circle,
                border: Border.all(color: _accentRed.withOpacity(0.2)),
              ),
              child: const Icon(Icons.error_outline_rounded,
                  color: _accentRed, size: 36),
            ),
            const SizedBox(height: 16),
            const Text(
              'Something went wrong',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textMuted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: _loadDashboard,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_accentBlue, _accentBlueDark],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Retry',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Follow-up Dialog ──────────────────────────────────────────────────────

  Future<void> _openFollowUpDialog(_LeadCardItem item) async {
    final followupNotesCtrl =
        TextEditingController(text: item.followupNotes);
    DateTime selectedNextDate =
        _parseDateTime(item.followup?['nextFollowupDate']) ?? DateTime.now();
    String selectedStatus = item.followupStatus.isNotEmpty
        ? item.followupStatus
        : 'Interested';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setBottomState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF0D1117),
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Title row
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _accentBlue.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.add_task_rounded,
                              color: _accentBlue, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Add Follow-Up',
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              item.leadName.isEmpty
                                  ? 'Enquiry'
                                  : item.leadName,
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Status label
                    const Text(
                      'Status',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withOpacity(0.1)),
                      ),
                      child: DropdownButtonFormField<String>(
                        value: selectedStatus,
                        dropdownColor: const Color(0xFF1F2937),
                        borderRadius: BorderRadius.circular(14),
                        decoration: const InputDecoration(
                          filled: true,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                        ),
                        style: const TextStyle(
                            color: _textPrimary, fontSize: 14),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded,
                            color: _textSecondary),
                        items: const [
                          'Interested',
                          'Still Interested',
                          'Deal Closed',
                          'Deal Lost',
                          'Not Interested',
                        ]
                            .map((s) => DropdownMenuItem(
                                value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setBottomState(
                                () => selectedStatus = v);
                          }
                        },
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Next follow-up date
                    const Text(
                      'Next Follow-up Date',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedNextDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                          builder: (context, child) => Theme(
                            data: Theme.of(context).copyWith(
                              dialogTheme: const DialogThemeData(
                                  backgroundColor:
                                      Color(0xFF111827)),
                              colorScheme:
                                  ColorScheme.dark(
                                primary: _accentBlue,
                                surface: const Color(0xFF111827),
                              ),
                            ),
                            child: child ?? const SizedBox(),
                          ),
                        );
                        if (picked != null) {
                          setBottomState(
                              () => selectedNextDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.1)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month_rounded,
                                color: _accentBlue, size: 18),
                            const SizedBox(width: 10),
                            Text(
                              _formatDateOnly(selectedNextDate),
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                                Icons.keyboard_arrow_right_rounded,
                                color: _textMuted,
                                size: 18),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Notes
                    const Text(
                      'Notes',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withOpacity(0.1)),
                      ),
                      child: TextField(
                        controller: followupNotesCtrl,
                        minLines: 3,
                        maxLines: 5,
                        style: const TextStyle(
                            color: _textPrimary, fontSize: 14, height: 1.5),
                        decoration: const InputDecoration(
                          filled: true,
                          fillColor: Colors.transparent,
                          hintText:
                              'Add your follow-up notes here…',
                          hintStyle:
                              TextStyle(color: _textMuted, fontSize: 13),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Actions
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color:
                                    Colors.white.withOpacity(0.06),
                                borderRadius:
                                    BorderRadius.circular(14),
                                border: Border.all(
                                    color: Colors.white
                                        .withOpacity(0.1)),
                              ),
                              child: const Center(
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: () async {
                              final navigator = Navigator.of(ctx);
                              final messenger =
                                  ScaffoldMessenger.of(context);
                              final notes =
                                  followupNotesCtrl.text.trim();
                              if (notes.isEmpty) {
                                messenger.showSnackBar(
                                  _snack(
                                    'Please add notes before saving.',
                                    icon: Icons.info_outline_rounded,
                                    color: _accentOrange,
                                  ),
                                );
                                return;
                              }

                              navigator.pop();

                              final saveResult =
                                  await ApiService.saveLeadFollowup(
                                enquiryId: item.enquiryId,
                                followupId: item.followupId,
                                customerName: item.leadName,
                                customerPhone: item.phone,
                                enquiryNotes: item.enquiryMessage,
                                status: selectedStatus,
                                followupNotes: notes,
                                followupDate: DateTime.now(),
                                nextFollowupDate: selectedNextDate,
                              );

                              if (!mounted) return;
                              if (saveResult.success) {
                                await _loadDashboard();
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  _snack(
                                    'Follow-up saved successfully!',
                                    icon: Icons.check_circle_rounded,
                                    color: _accentGreen,
                                  ),
                                );
                              } else {
                                messenger.showSnackBar(
                                  _snack(
                                    saveResult.message ??
                                        'Follow-up could not be saved.',
                                    icon: Icons.error_outline_rounded,
                                    color: _accentRed,
                                  ),
                                );
                              }
                            },
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    _accentBlue,
                                    _accentBlueDark,
                                  ],
                                ),
                                borderRadius:
                                    BorderRadius.circular(14),
                              ),
                              child: const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.save_rounded,
                                      color: Colors.white, size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'Save Follow-Up',
                                    style: TextStyle(
                                      color: Colors.white,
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
                  ],
                ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _fetchFollowupHistory(
      int enquiryId) async {
    final result = await ApiService.getLeadFollowupHistory(enquiryId);
    if (result.success && result.data != null) {
      final history = result.data!.toList();
      history.sort((a, b) {
        final aDate = _parseDateTime(a['followupDate']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = _parseDateTime(b['followupDate']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return history;
    }

    final fallback = _followups
        .where((f) =>
            _toInt(f['vehicleEnquiryFollowpEnquiryId']) == enquiryId)
        .toList();
    fallback.sort((a, b) {
      final aDate = _parseDateTime(a['followupDate']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = _parseDateTime(b['followupDate']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return fallback;
  }

  Future<void> _showHistory(_LeadCardItem item) async {
    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: _accentBlue,
        ),
      ),
    );

    final history = await _fetchFollowupHistory(item.enquiryId);

    if (!mounted) return;
    Navigator.pop(context); // close loader

    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) =>
            _LeadHistoryScreen(item: item, history: history),
        transitionsBuilder: (_, animation, __, child) {
          final slide = Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
          return SlideTransition(position: slide, child: child);
        },
      ),
    );
  }

  // ── Delete ────────────────────────────────────────────────────────────────

  Future<void> _confirmDeleteEnquiry(_LeadCardItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF111827),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _accentRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.delete_outline_rounded,
                    color: _accentRed, size: 20),
              ),
              const SizedBox(width: 12),
              const Text('Delete Enquiry',
                  style: TextStyle(
                      color: _textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700)),
            ],
          ),
          content: Text(
            'Are you sure you want to delete the enquiry from ${item.leadName}? This action cannot be undone.',
            style: const TextStyle(color: _textSecondary, fontSize: 14, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel',
                  style: TextStyle(color: _textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentRed,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final messenger = ScaffoldMessenger.of(context);
    final result = await ApiService.deleteEnquiry(item.enquiryId);
    if (!mounted) return;

    if (result.success) {
      await _loadDashboard();
      messenger.showSnackBar(
        _snack('Enquiry deleted.',
            icon: Icons.check_circle_rounded, color: _accentGreen),
      );
    } else {
      messenger.showSnackBar(
        _snack(result.message ?? 'Unable to delete enquiry.',
            icon: Icons.error_outline_rounded, color: _accentRed),
      );
    }
  }

  // ── Phone ─────────────────────────────────────────────────────────────────

  Future<void> _launchPhoneCall(String phone) async {
    final rawPhone = phone.replaceAll(RegExp(r'[^+0-9]'), '');
    if (rawPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        _snack('No phone number available.',
            icon: Icons.info_outline_rounded, color: _accentOrange),
      );
      return;
    }
    final uri = Uri.parse('tel:$rawPhone');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        _snack('Unable to open dialer.',
            icon: Icons.error_outline_rounded, color: _accentRed),
      );
    }
  }

  // ── Snack helper ──────────────────────────────────────────────────────────

  SnackBar _snack(String msg,
      {required IconData icon, required Color color}) {
    return SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      backgroundColor: const Color(0xFF111827),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(msg,
                style: const TextStyle(color: _textPrimary, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  // ── Colour helpers ────────────────────────────────────────────────────────

  Color _statusColor(String bucket) {
    return _accentBlue;
  }

  Color _followupStatusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('deal closed')) return _accentBlue;
    if (s.contains('deal lost') || s.contains('not interested')) {
      return _accentBlue;
    }
    if (s.contains('still interested')) return _accentBlue;
    if (s.contains('interested')) return _accentBlue;
    return _accentBlue;
  }

  // ── Date helpers ──────────────────────────────────────────────────────────

  String _leadTypeFromStatus(String? status) {
    final normalized = (status ?? '').toString();
    if (normalized.toLowerCase().contains('interested')) return 'Interested';
    if (normalized.toLowerCase().contains('deal closed')) return 'Closed';
    if (normalized.toLowerCase().contains('deal lost') ||
        normalized.toLowerCase().contains('not interested')) return 'Closed';
    return 'Converted';
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  DateTime? _parseDateTime(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        return DateTime.parse(raw);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String _formatDateOnly(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  String _formatDayDate(DateTime? date) {
    final safe = date ?? DateTime.now();
    final d = safe.day.toString().padLeft(2, '0');
    final m = safe.month.toString().padLeft(2, '0');
    return '$d/$m/${safe.year}';
  }
}

// ════════════════════════════════════════════════════════════════════════════
// HISTORY SCREEN
// ════════════════════════════════════════════════════════════════════════════

class _LeadHistoryScreen extends StatelessWidget {
  const _LeadHistoryScreen(
      {required this.item, required this.history});

  final _LeadCardItem item;
  final List<Map<String, dynamic>> history;

  DateTime? _parseDateTime(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        return DateTime.parse(raw);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String _fmt(DateTime? d) {
    if (d == null) return '—';
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final h = d.hour > 12
        ? d.hour - 12
        : (d.hour == 0 ? 12 : d.hour);
    final min = d.minute.toString().padLeft(2, '0');
    final ap = d.hour < 12 ? 'AM' : 'PM';
    return '$day/$m/${d.year}  $h:$min $ap';
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('deal closed')) return _accentBlue;
    if (s.contains('deal lost') || s.contains('not interested')) {
      return _accentBlue;
    }
    if (s.contains('still interested')) return _accentBlue;
    if (s.contains('interested')) return _accentBlue;
    return _accentBlue;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: BackdropFilter(
                          filter:
                              ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.06),
                              borderRadius:
                                  BorderRadius.circular(14),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.1)),
                            ),
                            child: const Icon(
                                Icons.arrow_back_rounded,
                                color: _textPrimary,
                                size: 20),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Follow-up History',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          Text(
                            'All follow-up entries for this lead',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Lead info card
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(255, 255, 255, 0.03),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.4)),
                      ),
                      child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.4)),
                        ),
                        child: Center(
                          child: Text(
                            item.leadName.isNotEmpty
                                ? item.leadName
                                    .trim()
                                    .split(' ')
                                    .take(2)
                                    .map((w) => w[0])
                                    .join()
                                    .toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.leadName.isEmpty
                                  ? 'Unknown'
                                  : item.leadName,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.phone_rounded,
                                    color: _accentBlue, size: 13),
                                const SizedBox(width: 4),
                                Text(
                                  item.phone.isEmpty
                                      ? 'No phone'
                                      : item.phone,
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            if (item.leadStatus.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Status: ${item.leadStatus}',
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${history.length} entries',
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
                ),
              ),

              const SizedBox(height: 16),

              // ── Timeline
              Expanded(
                child: history.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: _accentPurple.withOpacity(0.08),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: _accentPurple.withOpacity(0.2)),
                              ),
                              child: const Icon(
                                  Icons.history_toggle_off_rounded,
                                  color: _accentPurple,
                                  size: 32),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No follow-up history yet',
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Follow-up entries will appear here',
                              style: TextStyle(
                                  color: _textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding:
                            const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        physics: const BouncingScrollPhysics(),
                        itemCount: history.length,
                        itemBuilder: (_, index) {
                          final entry = history[index];
                          final followupDate = _parseDateTime(
                              entry['followupDate']);
                          final nextDate = _parseDateTime(
                              entry['nextFollowupDate']);
                          final status =
                              entry['status']?.toString() ?? '';
                          final notes =
                              entry['followupNotes']?.toString() ?? '';
                          final isLast =
                              index == history.length - 1;
                          final statusColor =
                              _statusColor(status);

                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment:
                                  CrossAxisAlignment.stretch,
                              children: [
                                // Timeline connector
                                SizedBox(
                                  width: 40,
                                  child: Column(
                                    children: [
                                      if (index > 0)
                                        Container(
                                          width: 2,
                                          height: 18,
                                          color: _textMuted.withOpacity(0.2),
                                        )
                                      else
                                        const SizedBox(height: 18),
                                      Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      if (!isLast)
                                        Expanded(
                                          child: Container(
                                            width: 2,
                                            color: _textMuted.withOpacity(0.2),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                // Card
                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.only(
                                        left: 8, bottom: 12),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                                        child: Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: const Color.fromRGBO(255, 255, 255, 0.03),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                                color: Colors.white.withOpacity(0.4)),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                            horizontal: 9,
                                                            vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: statusColor
                                                          .withOpacity(0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              20),
                                                    ),
                                                    child: Text(
                                                      status.isEmpty
                                                          ? 'Follow-up'
                                                          : status,
                                                      style: TextStyle(
                                                        color: statusColor,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  const Spacer(),
                                                  Text(
                                                    _fmt(followupDate),
                                                    style: const TextStyle(
                                                      color: _textMuted,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              if (notes.isNotEmpty) ...[
                                                const SizedBox(height: 10),
                                                Text(
                                                  notes,
                                                  style: const TextStyle(
                                                    color: _textSecondary,
                                                    fontSize: 13,
                                                    height: 1.5,
                                                  ),
                                                ),
                                              ],
                                              if (nextDate != null) ...[
                                                const SizedBox(height: 10),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 6),
                                                  decoration: BoxDecoration(
                                                    color: _accentOrange
                                                        .withOpacity(0.08),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                          Icons
                                                              .calendar_today_rounded,
                                                          color:
                                                              _accentOrange,
                                                          size: 12),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        'Next: ${_fmt(nextDate).split('  ').first}',
                                                        style: const TextStyle(
                                                          color: _accentOrange,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// DATA MODEL
// ════════════════════════════════════════════════════════════════════════════

class _LeadCardItem {
  _LeadCardItem({
    required this.lead,
    required this.followup,
    required this.bucket,
  });

  final Map<String, dynamic> lead;
  final Map<String, dynamic>? followup;
  final String bucket;

  int get enquiryId =>
      lead['vehicleEnquiryId'] ??
      followup?['vehicleEnquiryFollowpEnquiryId'] ??
      0;
  int get followupId => _toInt(followup?['vehicleEnquiryFollowpId']);

  String get leadName =>
      (lead['enquirerName'] ?? followup?['customerName'] ?? '').toString();
  String get phone =>
      (lead['phone'] ?? followup?['customerPhone'] ?? '').toString();
  String get enquiryMessage =>
      (lead['vehicleEnquiryMessage'] ?? followup?['enquiryNotes'] ?? '')
          .toString();
  String get leadStatus =>
      (lead['vehicleEnquiryStatus'] ?? followup?['status'] ?? '').toString();
  String get followupStatus =>
      (followup?['status'] ?? '').toString();
  String get followupNotes =>
      (followup?['followupNotes'] ?? '').toString();
  DateTime get leadDate => _parseDateTime(lead['enquiryDate']);
  bool get isNewLead {
    final status =
        (lead['vehicleEnquiryStatus'] ?? '').toString().toLowerCase();
    final leadType = (lead['leadType'] ?? '').toString().toLowerCase();
    return status.contains('new') ||
        leadType.contains('new lead') ||
        leadType.contains('newlead');
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static DateTime _parseDateTime(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        return DateTime.parse(raw);
      } catch (_) {
        return DateTime.fromMillisecondsSinceEpoch(0);
      }
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
