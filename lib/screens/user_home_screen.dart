import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/motorwheel_logo.dart';
import '../widgets/user_drawer.dart';
import '../services/api_service.dart';
import 'package:shimmer/shimmer.dart';
import 'marketplace_screen.dart' show CarDetailScreen;

enum _SortOption { newest, priceLowHigh, priceHighLow }

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _vehicles = [];

  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  String _searchQuery = '';

  _SortOption _sortOption = _SortOption.newest;

  int _currentPage = 1;
  static const int _itemsPerPage = 15;
  final ScrollController _scrollController = ScrollController();

  double _minPriceBound = 0;
  double _maxPriceBound = 0;
  RangeValues? _priceRange;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() {
        _searchQuery = _searchCtrl.text.trim().toLowerCase();
        _currentPage = 1;
      });
    });
    _loadVehicles();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadVehicles({bool forceRefresh = false}) async {
    final hasExistingData = _vehicles.isNotEmpty;
    setState(() {
      _error = null;
      _currentPage = 1;
      _isLoading = !hasExistingData;
    });

    final result = await ApiService.getVehicles(forceRefresh: forceRefresh);

    if (!mounted) return;

    if (result.success) {
      // 1. Map immediately to render the list ASAP (without waiting for user details)
      final mapped = (result.data ?? []).map(_mapVehicle).toList();

      double minP = 0;
      double maxP = 0;
      if (mapped.isNotEmpty) {
        final prices = mapped.map((v) => _toDouble(v['priceValue'])).toList();
        minP = prices.reduce((a, b) => a < b ? a : b);
        maxP = prices.reduce((a, b) => a > b ? a : b);
        if (maxP <= minP) maxP = minP + 1;
      }

      setState(() {
        _vehicles = mapped;
        _isLoading = false;
        _minPriceBound = minP;
        _maxPriceBound = maxP;
        _priceRange = null;
      });

      // 2. Do the heavy lifting (user fetch & image precaching) in the background
      Future.microtask(() async {
        if (!mounted) return;
        
        // Fetch any missing user info
        await ApiService.primeVehicleUserCacheForVehicles(result.data ?? []);
        
        if (!mounted) return;
        // Re-map with the new user info and update UI (this populates missing locations)
        final mappedUpdated = (result.data ?? []).map(_mapVehicle).toList();
        setState(() {
          _vehicles = mappedUpdated;
        });

        // Precache images for the vehicles to prevent lag when clicking details
        for (final m in mappedUpdated.take(20)) {
          final images = m['images'] as List<String>? ?? [];
          for (final img in images) {
            try { precacheImage(NetworkImage(img), context); } catch (_) {}
          }
        }
      });
    } else {
      setState(() {
        _isLoading = false;
        _error = result.message ?? 'Failed to load listings.';
      });
    }
  }

  Map<String, dynamic> _mapVehicle(Map<String, dynamic> raw) {
    final brand = raw['vehicleBrand']?['vehicleBrandName']?.toString() ?? '';
    final rawTitle = raw['vehicleTitle']?.toString() ?? '';
    final title = [brand, rawTitle].where((s) => s.isNotEmpty).join(' ').trim();

    final variant = raw['vehicleVariant']?['vehicleVariantName']?.toString() ?? '';
    final fuel = raw['vehicleFuel']?['vehicleFuelName']?.toString() ?? '';
    final transmission =
        raw['vehicleTransmission']?['vehicleTransmissionName']?.toString() ?? '';
    final owners = (raw['vehicleNoOfOwners'] ?? 0).toString();
    final ownerLabel = 'Owner${owners == '1' ? '' : 's'}';

    final kmValue = _asNum(raw['vehicleKmdriven']);
    final priceValue = _asNum(raw['vehicleSalesValue']);

    final subtitleParts = [variant, fuel].where((s) => s.isNotEmpty).join(' ');
    final subtitle = subtitleParts.isEmpty
        ? '$owners $ownerLabel'
        : '$subtitleParts · $owners $ownerLabel';

    final vehicleUser = ApiService.resolveVehicleUser(raw);
    final pincodeList = ApiService.normalizePincodeList(vehicleUser?['pincodeList']);

    // Seller fields
    final sellerName = vehicleUser?['vehicleUserName']?.toString() ?? '';
    final sellerPhone = vehicleUser?['vehicleuserCompanyPhone']?.toString() ?? '';
    final sellerEmail = vehicleUser?['vehicleuserEmail']?.toString() ?? '';
    final sellerAddress = vehicleUser?['vehicleUserCompanyAddress']?.toString() ??
        vehicleUser?['vehicleuserAddress']?.toString() ??
        vehicleUser?['vehicleUserAddress']?.toString() ??
        vehicleUser?['address']?.toString() ??
        '';

    // Pincode/area fallbacks
    String pincode = pincodeList?['pincode']?.toString() ?? '';
    if (pincode.isEmpty) pincode = vehicleUser?['vehicleUserCompanyPincode']?.toString() ?? '';
    if (pincode.isEmpty) pincode = vehicleUser?['vehicleuserCompanyPincode']?.toString() ?? '';
    if (pincode.isEmpty) pincode = vehicleUser?['pincode']?.toString() ?? '';

    String district = pincodeList?['district']?.toString() ?? '';
    if (district.isEmpty) district = vehicleUser?['district']?.toString() ?? '';
    if (district.isEmpty) district = vehicleUser?['District']?.toString() ?? '';

    String area = pincodeList?['area']?.toString() ?? '';
    if (area.isEmpty) area = vehicleUser?['area']?.toString() ?? '';
    if (area.isEmpty) area = vehicleUser?['Area']?.toString() ?? '';

    String shortArea = pincodeList?['shortArea']?.toString() ?? '';
    if (shortArea.isEmpty) shortArea = pincodeList?['shortarea']?.toString() ?? '';
    if (shortArea.isEmpty) shortArea = vehicleUser?['shortArea']?.toString() ?? '';
    if (shortArea.isEmpty) shortArea = vehicleUser?['shortarea']?.toString() ?? '';
    if (shortArea.isEmpty && area.isNotEmpty) shortArea = area.replaceAll('|', ',');

    final city = vehicleUser?['vehicleUserCompanyCity']?.toString() ??
        vehicleUser?['vehicleuserCompanyCity']?.toString() ??
        vehicleUser?['vehicleUserCity']?.toString() ??
        vehicleUser?['vehicleuserCity']?.toString() ??
        vehicleUser?['city']?.toString() ??
        '';

    final state = vehicleUser?['vehicleUserCompanyState']?.toString() ??
        vehicleUser?['vehicleuserCompanyState']?.toString() ??
        vehicleUser?['vehicleUserState']?.toString() ??
        vehicleUser?['vehicleuserState']?.toString() ??
        vehicleUser?['state']?.toString() ??
        '';

    final rawLocation = raw['location']?.toString() ?? raw['vehicleLocation']?.toString() ?? '';

    // Location rendered in UI: prefer shortArea -> district -> raw location -> city -> seller address
    String location = shortArea;
    if (location.isEmpty) location = district;
    if (location.isEmpty) location = rawLocation;
    if (location.isEmpty) location = city;
    if (location.isEmpty) location = sellerAddress;
    if (location.isEmpty) location = pincode;
    if (location.isEmpty) location = state;

    final images = <String>[];
    for (final key in [
      'vehicleThumpnailPath',
      'vehiclePhotoPath',
      'vehiclePhotoPath1',
      'vehiclePhotoPath2',
      'vehiclePhotoPath3',
      'vehiclePhotoPath4',
      'vehiclePhotoPath5',
    ]) {
      final path = raw[key]?.toString();
      if (path != null && path.isNotEmpty) {
        images.add(ApiService.vehicleImageUrl(path));
      }
    }

    final noteRaw = raw['vehicleGarageNote']?.toString() ?? '';
    final description =
        noteRaw.replaceAll('\r\n', ' ').replaceAll('\n', ' ').trim();

    return {
      'id': raw['vehicleId'],
      'title': title.isEmpty ? 'Untitled listing' : title,
      'subtitle': subtitle,
      'price': _formatIndianCurrency(priceValue),
      'priceValue': priceValue,
      'entryDate': raw['vehicleEntryDate']?.toString() ?? '',
      'year': raw['vehicleYear']?.toString() ?? '—',
      'transmission': transmission.isEmpty ? '—' : transmission,
      'owners': owners,
      'fuel': fuel.isEmpty ? '—' : fuel,
      'kmDriven': _formatThousands(kmValue),
      'location': location.isEmpty ? '—' : location,
      'sellerName': sellerName,
      'sellerPhone': sellerPhone,
      'sellerEmail': sellerEmail,
      'sellerAddress': sellerAddress,
      'pincode': pincode,
      'district': district,
      'area': area,
      'shortArea': shortArea,
      'description':
          description.isEmpty ? 'No additional description provided.' : description,
      'images': images,
      'specs': [
        raw['vehicleYear']?.toString() ?? '—',
        '${_formatThousands(kmValue)} km',
        if (location.isNotEmpty && location != '—') location,
      ],
      'features': const <String>[],
    };
  }

  num _asNum(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  List<Map<String, dynamic>> get _filteredVehicles {
    final range = _priceRange ?? RangeValues(_minPriceBound, _maxPriceBound);

    var list = _vehicles.where((v) {
      final matchesSearch = _searchQuery.isEmpty ||
          v['title'].toString().toLowerCase().contains(_searchQuery) ||
          v['subtitle'].toString().toLowerCase().contains(_searchQuery) ||
          v['location'].toString().toLowerCase().contains(_searchQuery);

      final price = _toDouble(v['priceValue']);
      final matchesPrice = price >= range.start && price <= range.end;

      return matchesSearch && matchesPrice;
    }).toList();

    switch (_sortOption) {
      case _SortOption.priceLowHigh:
        list.sort((a, b) => _toDouble(a['priceValue']).compareTo(_toDouble(b['priceValue'])));
        break;
      case _SortOption.priceHighLow:
        list.sort((a, b) => _toDouble(b['priceValue']).compareTo(_toDouble(a['priceValue'])));
        break;
      case _SortOption.newest:
        list.sort((a, b) {
          final da =
              DateTime.tryParse(a['entryDate'].toString()) ?? DateTime(1970);
          final db =
              DateTime.tryParse(b['entryDate'].toString()) ?? DateTime(1970);
          return db.compareTo(da);
        });
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredVehicles;
    final int totalPages =
        (filtered.isEmpty) ? 1 : (filtered.length / _itemsPerPage).ceil();
    final paginated = filtered
        .skip((_currentPage - 1) * _itemsPerPage)
        .take(_itemsPerPage)
        .toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.black,
        endDrawer: UserDrawer(
          currentRoute: '/user_home',
          onLogout: () {
            Navigator.pushReplacementNamed(context, '/start');
          },
          onNavigate: (route) async {
            final result = await Navigator.pushNamed(context, route);
            if (result == true) {
              await Future.delayed(const Duration(milliseconds: 500));
              _loadVehicles(forceRefresh: true);
            }
          },
        ),
        body: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _searchFocusNode.unfocus(),
            child: RefreshIndicator(
              onRefresh: () => _loadVehicles(forceRefresh: true),
              color: const Color(0xFF3B82F6),
              backgroundColor: const Color(0xFF11141C),
              child: SingleChildScrollView(
                controller: _scrollController,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Logo header + menu button ──
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const MotorWheelLogo(
                                textColor: Colors.white,
                                blueColor: Color(0xFF2979FF),
                                fontSize: 20,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Welcome, ${ApiService.currentUserName}',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                            GestureDetector(
                              onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.15),
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(Icons.menu_rounded,
                                    color: Colors.white, size: 22),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // ── Search bar ────────────────────────────
                    _searchBar(),
                    const SizedBox(height: 12),

                    // ── Sort + price filter row ───────────────
                    Row(
                      children: [
                        _sortButton(),
                        const SizedBox(width: 10),
                        Expanded(child: _priceFilterButton()),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (_error != null) _errorBanner(_error!),
                    if (_error != null) const SizedBox(height: 16),

                    if (_isLoading) _loadingIndicator(),

                    if (!_isLoading && _error == null) ...[
                      Text(
                        '${filtered.length} car${filtered.length == 1 ? '' : 's'} found',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (filtered.isEmpty)
                        _emptyState('No cars match your filters'),

                      ...paginated.map((car) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: GestureDetector(
                              onTap: () => _openCarDetail(context, car),
                              child: _carCard(
                                title: car['title'],
                                price: car['price'],
                                subtitle: car['subtitle'],
                                image: (car['images'] as List<String>)
                                        .isNotEmpty
                                    ? (car['images'] as List<String>).first
                                    : '',
                                specs: List<String>.from(car['specs']),
                              ),
                            ),
                          )),
                      const SizedBox(height: 12),
                      if (totalPages > 1)
                        _buildPaginationControls(totalPages),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Search bar ──────────────────────────────────────────────────
  Widget _searchBar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.4)),
          ),
          child: TextField(
            controller: _searchCtrl,
            focusNode: _searchFocusNode,
            cursorColor: const Color(0xFF3B82F6),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600),
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchFocusNode.unfocus(),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.transparent,
              hintText: 'Search by model, brand, or location',
              hintStyle: TextStyle(
                  color: Colors.white.withOpacity(0.45), fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded,
                  color: Colors.white70, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white70, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _searchFocusNode.unfocus();
                      },
                    )
                  : null,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            ),
          ),
        ),
      ),
    );
  }

  // ── Sort button ─────────────────────────────────────────────────
  Widget _sortButton() {
    return PopupMenuButton<_SortOption>(
      color: const Color(0xFF11141C),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) => setState(() {
        _sortOption = value;
        _currentPage = 1;
      }),
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _SortOption.newest,
          child:
              Text('Newest first', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: _SortOption.priceLowHigh,
          child: Text('Price: Low to High',
              style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: _SortOption.priceHighLow,
          child: Text('Price: High to Low',
              style: TextStyle(color: Colors.white)),
        ),
      ],
      child: _filterChip(Icons.sort_rounded, _sortLabel(_sortOption)),
    );
  }

  String _sortLabel(_SortOption option) {
    switch (option) {
      case _SortOption.priceLowHigh:
        return 'Price: Low-High';
      case _SortOption.priceHighLow:
        return 'Price: High-Low';
      case _SortOption.newest:
        return 'Newest first';
    }
  }

  // ── Price filter ────────────────────────────────────────────────
  Widget _priceFilterButton() {
    final hasData = _maxPriceBound > _minPriceBound;
    final range =
        _priceRange ?? RangeValues(_minPriceBound, _maxPriceBound);
    final isActive = _priceRange != null &&
        (range.start > _minPriceBound || range.end < _maxPriceBound);

    return GestureDetector(
      onTap: hasData ? _openPriceFilterSheet : null,
      child: Opacity(
        opacity: hasData ? 1 : 0.4,
        child: _filterChip(
          Icons.currency_rupee_rounded,
          isActive
              ? '${_formatIndianCurrency(range.start)} - ${_formatIndianCurrency(range.end)}'
              : 'Price',
        ),
      ),
    );
  }

  void _openPriceFilterSheet() {
    var tempRange =
        _priceRange ?? RangeValues(_minPriceBound, _maxPriceBound);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    20,
                    24,
                    24 + MediaQuery.of(sheetContext).viewInsets.bottom,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF11141C).withOpacity(0.96),
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28)),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter by price',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800),
                          ),
                          GestureDetector(
                            onTap: () => setSheetState(
                              () => tempRange = RangeValues(
                                  _minPriceBound, _maxPriceBound),
                            ),
                            child: const Text(
                              'Reset',
                              style: TextStyle(
                                  color: Color(0xFF3B82F6),
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${_formatIndianCurrency(tempRange.start)}  –  ${_formatIndianCurrency(tempRange.end)}',
                          style: const TextStyle(
                              color: Color(0xFF3B82F6),
                              fontSize: 15,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                      RangeSlider(
                        values: tempRange,
                        min: _minPriceBound,
                        max: _maxPriceBound,
                        activeColor: const Color(0xFF3B82F6),
                        inactiveColor: Colors.white24,
                        onChanged: (values) =>
                            setSheetState(() => tempRange = values),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _priceRange = tempRange;
                              _currentPage = 1;
                            });
                            Navigator.pop(sheetContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3B82F6),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(14)),
                          ),
                          child: const Text('Apply',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
                        ),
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

  // ── Filter chip ─────────────────────────────────────────────────
  Widget _filterChip(IconData icon, String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFF3B82F6), size: 16),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Loading / error / empty states ──────────────────────────────
  Widget _loadingIndicator() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Shimmer.fromColors(
        key: const ValueKey('user-home-loading'),
        period: const Duration(milliseconds: 700),
        baseColor: const Color(0xFF1F222A),
        highlightColor: const Color(0xFF2E3239),
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: 5,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              height: 112,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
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
        border:
            Border.all(color: accent.withOpacity(0.35), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
                color: accent.withOpacity(0.15),
                shape: BoxShape.circle),
            child: const Icon(Icons.priority_high_rounded,
                color: accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: _loadVehicles,
            style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF3B82F6)),
            child: const Text('Retry',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _emptyState([String? message]) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded,
                color: Colors.white.withOpacity(0.3), size: 40),
            const SizedBox(height: 12),
            Text(
              message ?? 'No cars match your filters',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.6),
                  fontSize: 13,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }


  Future<void> _precacheVehicleImages(BuildContext context, List<String> images) async {
    final imageProviders = images
        .where((url) => url.isNotEmpty)
        .map((url) => CachedNetworkImageProvider(url))
        .toList(growable: false);
    await Future.wait(imageProviders.map((provider) => precacheImage(provider, context).catchError((_) {})));
  }

  // ── Car detail navigation ───────────────────────────────────────
  void _openCarDetail(BuildContext context, Map<String, dynamic> car) {
    final images = (car['images'] as List<dynamic>?)
            ?.map((e) => e?.toString() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(growable: false) ??
        <String>[];
    Future.microtask(() => _precacheVehicleImages(context, images));

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CarDetailScreen(car: car)),
    );
  }

  // ── Car card ────────────────────────────────────────────────────
  Widget _carCard({
    required String title,
    required String price,
    required String subtitle,
    required String image,
    required List<String> specs,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.03),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: image.isEmpty
                    ? Container(
                        width: 132,
                        height: 104,
                        color:
                            const Color.fromRGBO(255, 255, 255, 0.06),
                        alignment: Alignment.center,
                        child: const Icon(
                            Icons.image_not_supported_rounded,
                            color: Colors.white54),
                      )
                    : CachedNetworkImage(
                        imageUrl: image,
                        width: 132,
                        height: 104,
                        fit: BoxFit.cover,
                        fadeInDuration: Duration.zero,
                        placeholder: (context, url) => Container(
                          width: 132,
                          height: 104,
                          color: const Color.fromRGBO(255, 255, 255, 0.06),
                        ),
                        errorWidget: (context, url, error) => Container(
                          width: 132,
                          height: 104,
                          color: const Color.fromRGBO(255, 255, 255, 0.06),
                          alignment: Alignment.center,
                          child: const Icon(
                              Icons.image_not_supported_rounded,
                              color: Colors.white54),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            price,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF3B82F6),
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color.fromRGBO(255, 255, 255, 0.75),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: specs.take(5).map((spec) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(
                                    255, 255, 255, 0.04),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.35)),
                              ),
                              child: Text(
                                spec,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Pagination ──────────────────────────────────────────────────
  void _changePage(int newPage) {
    setState(() => _currentPage = newPage);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _buildPaginationControls(int totalPages) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _paginationButton(
            icon: Icons.chevron_left_rounded,
            onTap: _currentPage > 1
                ? () => _changePage(_currentPage - 1)
                : null,
          ),
          const SizedBox(width: 16),
          RichText(
            text: TextSpan(
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              children: [
                const TextSpan(text: 'Page '),
                TextSpan(
                  text: '$_currentPage',
                  style: const TextStyle(color: Color(0xFF3B82F6)),
                ),
                const TextSpan(text: ' of '),
                TextSpan(
                  text: '$totalPages',
                  style: const TextStyle(color: Color(0xFF3B82F6)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _paginationButton(
            icon: Icons.chevron_right_rounded,
            onTap: _currentPage < totalPages
                ? () => _changePage(_currentPage + 1)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _paginationButton(
      {required IconData icon, required VoidCallback? onTap}) {
    final isActive = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isActive
                  ? const Color.fromRGBO(255, 255, 255, 0.08)
                  : const Color.fromRGBO(255, 255, 255, 0.02),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive
                    ? const Color.fromRGBO(255, 255, 255, 0.12)
                    : const Color.fromRGBO(255, 255, 255, 0.04),
              ),
            ),
            child: Icon(
              icon,
              color: isActive
                  ? Colors.white
                  : Colors.white.withOpacity(0.3),
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Formatting helpers ────────────────────────────────────────────
String _formatIndianCurrency(num value) {
  final n = value.round();
  final isNegative = n < 0;
  final s = n.abs().toString();
  String formatted;
  if (s.length <= 3) {
    formatted = s;
  } else {
    final firstPart = s.substring(0, s.length - 3);
    final lastPart = s.substring(s.length - 3);
    final regex = RegExp(r'(\d)(?=(\d{2})+(?!\d))');
    final formattedFirst =
        firstPart.replaceAllMapped(regex, (m) => '${m[1]},');
    formatted = '$formattedFirst,$lastPart';
  }
  return '${isNegative ? '-' : ''}₹$formatted';
}

String _formatThousands(num value) {
  final n = value.round();
  final s = n.toString();
  final regex = RegExp(r'(\d)(?=(\d{3})+(?!\d))');
  return s.replaceAllMapped(regex, (m) => '${m[1]},');
}
