import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../services/api_service.dart';
import 'edit_vehicle_screen.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

enum _SortOption { newest, priceLowHigh, priceHighLow }

class _MarketplaceScreenState extends State<MarketplaceScreen> {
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
  RangeValues? _priceRange; // null until the user actually applies a filter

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
      final mapped = (result.data ?? []).map(_mapVehicle).toList();

      // Debug: log any listing where we couldn't derive a location so
      // we can inspect the raw payload returned by the server.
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

      // Keep the UI responsive by avoiding extra blocking work on the main thread.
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
          final images = (m['images'] as List<dynamic>?)
              ?.map((e) => e?.toString() ?? '')
              .where((e) => e.isNotEmpty)
              .toList(growable: false) ??
              <String>[];
          for (final img in images) {
            try {
              precacheImage(NetworkImage(img), context);
            } catch (_) {}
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

  // ── Maps a raw /api/Vehicles record onto the flat shape the UI
  // widgets below expect (title, subtitle, price, images, specs...) ──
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

    // Seller fields from vehicleUser
    final sellerName = vehicleUser?['vehicleUserName']?.toString() ?? '';
    final sellerPhone = vehicleUser?['vehicleuserCompanyPhone']?.toString() ?? '';
    final sellerEmail = vehicleUser?['vehicleuserEmail']?.toString() ?? '';
    final sellerAddress = vehicleUser?['vehicleUserCompanyAddress']?.toString() ??
        vehicleUser?['vehicleuserAddress']?.toString() ??
        vehicleUser?['vehicleUserAddress']?.toString() ??
        vehicleUser?['address']?.toString() ??
        '';

    // Pincode/area fallbacks: prefer pincodeList, then vehicleUser explicit fields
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
    final description = noteRaw.replaceAll('\r\n', ' ').replaceAll('\n', ' ').trim();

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
      'description': description.isEmpty ? 'No additional description provided.' : description,
      'images': images,
      'specs': [
        raw['vehicleYear']?.toString() ?? '—',
        '${_formatThousands(kmValue)} km',
        if (location.isNotEmpty && location != '—') location,
      ],
      'features': const <String>[], // not exposed by this endpoint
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

  // ── Filtering + sorting ─────────────────────────────────────────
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
          final da = DateTime.tryParse(a['entryDate'].toString()) ?? DateTime(1970);
          final db = DateTime.tryParse(b['entryDate'].toString()) ?? DateTime(1970);
          return db.compareTo(da);
        });
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredVehicles;
    final int totalPages = (filtered.isEmpty) ? 1 : (filtered.length / _itemsPerPage).ceil();
    final paginated = filtered.skip((_currentPage - 1) * _itemsPerPage).take(_itemsPerPage).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
            // Tapping anywhere outside the search field drops focus, so the
            // cursor stops blinking once the user has moved on without typing.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _searchFocusNode.unfocus(),
              child: RefreshIndicator(
                onRefresh: () => _loadVehicles(forceRefresh: true),
                color: const Color(0xFF3B82F6),
                backgroundColor: const Color(0xFF11141C),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  // Also dismiss the keyboard/focus as soon as the user starts scrolling.
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Header ────────────────────────────────
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: _glassIcon(Icons.arrow_back_rounded),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text(
                                  'Marketplace',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Buy and sell your cars with trusted dealers',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // ── Search bar ────────────────────────────
                      _searchBar(),
                      const SizedBox(height: 12),

                      // ── Sort + price filter row ───────────────
                      Row(
                        children: [
                          _sortButton(),
                          const SizedBox(width: 10),
                          // Expanded lets this chip shrink instead of overflowing
                          // when the applied price range renders as a long string.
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

                        if (filtered.isEmpty) _emptyState(),

                        ...paginated.map((car) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GestureDetector(
                                onTap: () => _openCarDetail(context, car),
                                child: _carCard(
                                  title: car['title'],
                                  price: car['price'],
                                  subtitle: car['subtitle'],
                                  image: (car['images'] as List<String>).isNotEmpty
                                      ? (car['images'] as List<String>).first
                                      : '',
                                  specs: List<String>.from(car['specs']),
                                ),
                              ),
                            )),
                        const SizedBox(height: 12),
                        if (totalPages > 1) _buildPaginationControls(totalPages),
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

  // ── Search / sort / filter widgets ─────────────────────────────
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
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
            // Lets the keyboard's own "search"/"done" action drop focus too.
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchFocusNode.unfocus(),
            decoration: InputDecoration(
              // Explicitly transparent — without this, the app's default
              // TextField theme paints its own opaque white fill on top
              // of the glass Container behind it, which is why the bar
              // was showing up solid white with invisible white-on-white
              // text instead of the intended frosted-glass look.
              filled: true,
              fillColor: Colors.transparent,
              hintText: 'Search by model, brand, or location',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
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
              contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            ),
          ),
        ),
      ),
    );
  }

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
          child: Text('Newest first', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: _SortOption.priceLowHigh,
          child: Text('Price: Low to High', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: _SortOption.priceHighLow,
          child: Text('Price: High to Low', style: TextStyle(color: Colors.white)),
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

  Widget _priceFilterButton() {
    final hasData = _maxPriceBound > _minPriceBound;
    final range = _priceRange ?? RangeValues(_minPriceBound, _maxPriceBound);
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
    var tempRange = _priceRange ?? RangeValues(_minPriceBound, _maxPriceBound);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    24, 20, 24, 24 + MediaQuery.of(sheetContext).viewInsets.bottom,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF11141C).withOpacity(0.96),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter by price',
                            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          GestureDetector(
                            onTap: () => setSheetState(
                              () => tempRange = RangeValues(_minPriceBound, _maxPriceBound),
                            ),
                            child: const Text(
                              'Reset',
                              style: TextStyle(color: Color(0xFF3B82F6), fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Wrapped so very large amounts (crores) still fit on one
                      // line without overflowing the bottom sheet width.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${_formatIndianCurrency(tempRange.start)}  –  ${_formatIndianCurrency(tempRange.end)}',
                          style: const TextStyle(color: Color(0xFF3B82F6), fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      RangeSlider(
                        values: tempRange,
                        min: _minPriceBound,
                        max: _maxPriceBound,
                        activeColor: const Color(0xFF3B82F6),
                        inactiveColor: Colors.white24,
                        onChanged: (values) => setSheetState(() => tempRange = values),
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
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Apply', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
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

  Widget _filterChip(IconData icon, String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
              // Flexible + ellipsis: long price-range strings truncate cleanly
              // instead of forcing the row to overflow off-screen.
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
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
        key: const ValueKey('marketplace-loading'),
        baseColor: const Color(0xFF1F222A),
        highlightColor: const Color(0xFF2E3239),
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: 4,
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
        border: Border.all(color: accent.withOpacity(0.35), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: accent.withOpacity(0.15), shape: BoxShape.circle),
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
            onPressed: _loadVehicles,
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF3B82F6)),
            child: const Text('Retry', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, color: Colors.white.withOpacity(0.3), size: 40),
            const SizedBox(height: 12),
            Text(
              'No cars match your filters',
              style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13, fontWeight: FontWeight.w600),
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

  Widget _carCard({
    required String title,
    required String price,
    required String subtitle,
    required String image,
    required List<String> specs,
  }) {
    // OLX-style card: image left, details right with chips below
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        color: const Color.fromRGBO(255, 255, 255, 0.06),
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_not_supported_rounded, color: Colors.white54),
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
                          child: const Icon(Icons.image_not_supported_rounded, color: Colors.white54),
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
                      style: TextStyle(
                        color: const Color.fromRGBO(255, 255, 255, 0.75),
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
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(255, 255, 255, 0.04),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: Colors.white.withOpacity(0.35)),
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

  Widget _glassIcon(IconData icon) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.08)),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }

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
            onTap: _currentPage > 1 ? () => _changePage(_currentPage - 1) : null,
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
            onTap: _currentPage < totalPages ? () => _changePage(_currentPage + 1) : null,
          ),
        ],
      ),
    );
  }

  Widget _paginationButton({required IconData icon, required VoidCallback? onTap}) {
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
              color: isActive ? Colors.white : Colors.white.withOpacity(0.3),
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Formatting helpers ──────────────────────────────────────────────

// "8,45,000" style Indian digit grouping with a ₹ prefix.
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
    final formattedFirst = firstPart.replaceAllMapped(regex, (m) => '${m[1]},');
    formatted = '$formattedFirst,$lastPart';
  }
  return '${isNegative ? '-' : ''}₹$formatted';
}

// "54,000" style plain thousands grouping (used for km driven).
String _formatThousands(num value) {
  final n = value.round();
  final s = n.toString();
  final regex = RegExp(r'(\d)(?=(\d{3})+(?!\d))');
  return s.replaceAllMapped(regex, (m) => '${m[1]},');
}

// Convenience: build a detailed map of seller/pincode fields from a raw
// API vehicle record. Used by unit tests and can be reused elsewhere.
Map<String, dynamic> buildVehicleDetailData(Map<String, dynamic> raw) {
  final vehicleUser = ApiService.resolveVehicleUser(raw);
  final pincodeList = ApiService.normalizePincodeList(vehicleUser?['pincodeList']);

  final sellerName = vehicleUser?['vehicleUserName']?.toString() ?? '';
  final sellerPhone = vehicleUser?['vehicleuserCompanyPhone']?.toString() ?? '';
  final sellerEmail = vehicleUser?['vehicleuserEmail']?.toString() ?? '';
  final sellerAddress = vehicleUser?['vehicleUserCompanyAddress']?.toString() ??
      vehicleUser?['vehicleuserAddress']?.toString() ??
      vehicleUser?['vehicleUserAddress']?.toString() ??
      vehicleUser?['address']?.toString() ??
      '';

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

  String location = shortArea;
  if (location.isEmpty) location = district;
  if (location.isEmpty) location = sellerAddress;

  return {
    'sellerName': sellerName,
    'sellerPhone': sellerPhone,
    'sellerEmail': sellerEmail,
    'sellerAddress': sellerAddress,
    'pincode': pincode,
    'district': district,
    'area': area,
    'shortArea': shortArea,
    'location': location.isEmpty ? '—' : location,
  };
}

class CarDetailScreen extends StatefulWidget {
  final Map<String, dynamic> car;
  final bool showSellerInfo;

  const CarDetailScreen({
    super.key,
    required this.car,
    this.showSellerInfo = true,
  });

  @override
  State<CarDetailScreen> createState() => _CarDetailScreenState();
}

class _CarDetailScreenState extends State<CarDetailScreen> {
  late final PageController _pageController;
  int _currentPage = 0;
  late Map<String, dynamic> _car;
  bool _isFetchingDetail = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _car = Map<String, dynamic>.from(widget.car);
    _fetchFullVehicleIfNeeded();
  }

  bool _imagesPrecached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_imagesPrecached) {
      _imagesPrecached = true;
      final images = _normalizeImageList(_car['images']);
      for (final url in images) {
        try {
          precacheImage(NetworkImage(url), context);
        } catch (_) {}
      }
    }
  }

  Future<void> _fetchFullVehicleIfNeeded() async {
    try {
      final loc = (_car['location'] as String?) ?? '';
      final currentImages = _normalizeImageList(_car['images']);
      if (loc == '—' || loc.isEmpty || currentImages.length <= 1) {
        final id = _car['id'] ?? widget.car['id'];
        if (id is int) {
          setState(() => _isFetchingDetail = true);
          final res = await ApiService.getVehicle(id);
          if (res.success && res.data != null) {
            var detailRaw = res.data!;
            // If the vehicle record doesn't include nested vehicleUser, try
            // fetching the user by id so we can show their pincode/area.
            final vUser = detailRaw['vehicleUser'];
            final vUserId = detailRaw['vehicleUserId'];
            if ((vUser == null || vUser == '') && vUserId is int && vUserId > 0) {
              try {
                final ures = await ApiService.getUser(vUserId);
                if (ures.success && ures.data != null) {
                  detailRaw = {...detailRaw, 'vehicleUser': ures.data};
                }
              } catch (_) {}
            }
            final detailMap = buildVehicleDetailData(detailRaw);
            final detailImages = _buildVehicleImages(detailRaw);
            setState(() {
              _car = {
                ..._car,
                ...detailMap,
                if (detailImages.isNotEmpty) 'images': detailImages,
              };
            });
          }
        }
      }
    } catch (_) {
      // ignore fetch errors
    } finally {
      if (mounted) setState(() => _isFetchingDetail = false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<String> _buildVehicleImages(Map<String, dynamic> raw) {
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
    return images;
  }

  List<String> _normalizeImageList(dynamic rawImages) {
    if (rawImages is List) {
      return rawImages
          .map((e) => e?.toString() ?? '')
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return <String>[];
  }

  @override
  Widget build(BuildContext context) {
    final images = _normalizeImageList(_car['images']);
    final phoneNumber = (_car['sellerPhone']?.toString() ?? '').trim();
    final hasImages = images.isNotEmpty;
    final imageCount = hasImages ? images.length : 1;
    final features = ((_car['features'] ?? []) as List).map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList(growable: false);

    final title = _car['title']?.toString() ?? 'Untitled listing';
    final subtitle = _car['subtitle']?.toString() ?? '';
    final price = _car['price']?.toString() ?? 'Price unavailable';
    final transmission = _car['transmission']?.toString() ?? 'Unknown';
    final owners = _car['owners']?.toString() ?? '—';
    final fuel = _car['fuel']?.toString() ?? '—';
    final kmDriven = _car['kmDriven']?.toString() ?? '—';
    final year = _car['year']?.toString() ?? '—';
    final location = _car['location']?.toString() ?? 'Unknown';
    final description = _car['description']?.toString() ?? 'No description available.';

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: _glassIcon(Icons.arrow_back_rounded),
                        ),
                        const Spacer(),
                        if (hasImages)
                          GestureDetector(
                            onTap: () => _openImageViewer(context, images),
                            child: _glassIcon(Icons.fullscreen_rounded),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                    child: GestureDetector(
                      onTap: hasImages ? () => _openImageViewer(context, images) : null,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: SizedBox(
                          height: 250,
                          child: hasImages
                              ? PageView.builder(
                                  controller: _pageController,
                                  itemCount: imageCount,
                                  onPageChanged: (index) => setState(() => _currentPage = index),
                                  itemBuilder: (context, index) {
                                    return CachedNetworkImage(
                                      imageUrl: images[index],
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      fadeInDuration: Duration.zero,
                                      placeholder: (context, url) => Container(
                                        color: const Color.fromRGBO(255, 255, 255, 0.08),
                                      ),
                                      errorWidget: (context, url, error) => Container(
                                        color: const Color.fromRGBO(255, 255, 255, 0.08),
                                        alignment: Alignment.center,
                                        child: const Icon(Icons.image_not_supported_rounded, color: Colors.white54),
                                      ),
                                    );
                                  },
                                )
                              : Container(
                                  color: const Color.fromRGBO(255, 255, 255, 0.08),
                                  alignment: Alignment.center,
                                  child: const Icon(Icons.image_not_supported_rounded, color: Colors.white54, size: 40),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (hasImages)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(images.length, (index) {
                          final active = index == _currentPage;
                          return Container(
                            margin: const EdgeInsets.only(top: 10, right: 6),
                            width: active ? 18 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active ? const Color(0xFF3B82F6) : Colors.white24,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _car['title'],
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _car['subtitle'],
                          style: TextStyle(
                            color: const Color.fromRGBO(255, 255, 255, 0.7),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(59, 130, 246, 0.16),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            price,
                            style: const TextStyle(
                              color: Color(0xFF3B82F6),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Overview',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _DetailChip('Transmission', transmission),
                            _DetailChip('Owners', owners),
                            _DetailChip('Fuel', fuel),
                            _DetailChip('KM Driven', kmDriven),
                            _DetailChip('Year', year),
                            _DetailChip('Location', location),
                            if (phoneNumber.isNotEmpty)
                              _DetailChip('Phone', phoneNumber),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Description',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          style: TextStyle(
                            color: const Color.fromRGBO(255, 255, 255, 0.75),
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),

                        if (widget.showSellerInfo) ...[
                          const SizedBox(height: 14),
                          Builder(builder: (context) {
                            final sName = (_car['sellerName'] as String?) ?? '';
                            final sEmail = (_car['sellerEmail'] as String?) ?? '';
                            final sAddress = (_car['sellerAddress'] as String?) ?? '';
                            final sPincode = (_car['pincode'] as String?) ?? '';
                            final sDistrict = (_car['district'] as String?) ?? '';
                            final sArea = (_car['area'] as String?) ?? '';
                            final sShort = (_car['shortArea'] as String?) ?? '';

                            if (sName.isEmpty && sEmail.isEmpty && sAddress.isEmpty && sPincode.isEmpty && sDistrict.isEmpty && sArea.isEmpty && sShort.isEmpty) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Seller information',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Seller information not available for this listing.',
                                    style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              );
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Seller information',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (sName.isNotEmpty)
                                  Text(sName, style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 14)),
                                if (sEmail.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(sEmail, style: TextStyle(color: Colors.white70, fontSize: 13)),
                                ],
                                if (sAddress.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(sAddress, style: TextStyle(color: Colors.white70, fontSize: 13)),
                                ],
                                const SizedBox(height: 12),
                              ],
                            );
                          }),
                        ],
                        if (features.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'Key features',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: features.map((item) => _SpecChip(item)).toList(),
                          ),
                        ],
                        const SizedBox(height: 20),
                        if (!widget.showSellerInfo) ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextButton.icon(
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (c) => Dialog(
                                        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
                                        backgroundColor: Colors.transparent,
                                        child: Container(
                                          padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF11141C),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(
                                              color: Colors.white.withOpacity(0.08),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Delete Vehicle',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 24,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              const Text(
                                                'Are you sure you want to delete this vehicle?',
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 16,
                                                  height: 1.4,
                                                ),
                                              ),
                                              const SizedBox(height: 20),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.end,
                                                children: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(c, false),
                                                    child: const Text(
                                                      'Cancel',
                                                      style: TextStyle(
                                                        color: Colors.white54,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(c, true),
                                                    child: const Text(
                                                      'Delete',
                                                      style: TextStyle(
                                                        color: Color(0xFFEF4444),
                                                        fontWeight: FontWeight.w700,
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
                                    if (confirm == true) {
                                      final vehicleId = (_car['id'] is num) ? (_car['id'] as num).toInt() : int.tryParse(_car['id']?.toString() ?? '') ?? 0;
                                      final result = await ApiService.deleteVehicle(vehicleId);
                                      if (result.success) {
                                        Navigator.pop(context, true);
                                      } else {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text(result.message ?? 'Delete failed')),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                                  label: const Text('Delete Listing', style: TextStyle(color: Colors.white)),
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF6B6B),
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    final refreshed = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(builder: (_) => EditVehicleScreen(vehicle: _car)),
                                    );
                                    if (refreshed == true) {
                                      // Refresh detail
                                      _fetchFullVehicleIfNeeded();
                                    }
                                  },
                                  icon: const Icon(Icons.edit_rounded),
                                  label: const Text('Edit Listing'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF3B82F6),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: phoneNumber.isEmpty ? null : _launchPhoneCall,
                                  icon: const Icon(Icons.call_rounded),
                                  label: const Text('Call Now'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF3B82F6),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _shareVehicle,
                                  icon: const Icon(Icons.share_rounded),
                                  label: const Text('Share'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1F2937),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  Future<void> _launchPhoneCall() async {
    final rawPhone = ((_car['sellerPhone'] as String?) ?? '').trim();
    final normalizedPhone = rawPhone.replaceAll(RegExp(r'[^+0-9]'), '');
    if (normalizedPhone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number is available for this seller.')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: normalizedPhone);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the phone dialer right now.')),
      );
    }
  }

  void _shareVehicle() {
    final vehicleId = _car['id']?.toString() ?? '';
    if (vehicleId.isEmpty) return;
    
    final title = _car['title']?.toString() ?? 'Vehicle';
    final price = _car['price']?.toString() ?? '';
    final url = 'https://motorwheel.in/viewer?vehicleId=$vehicleId';
    
    SharePlus.instance.share(
      ShareParams(
        text: 'Check out this $title available for $price!\\n$url',
      ),
    );
  }

  void _openImageViewer(BuildContext context, List<String> images) {
    showDialog(
      context: context,
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.95),
      builder: (_) {
        return Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: PageView.builder(
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    return Center(
                      child: CachedNetworkImage(
                        imageUrl: images[index],
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: double.infinity,
                        fadeInDuration: Duration.zero,
                        placeholder: (context, url) => const Center(
                          child: CircularProgressIndicator(color: Colors.white54),
                        ),
                        errorWidget: (context, url, error) => const Center(
                          child: Icon(Icons.image_not_supported_rounded, color: Colors.white54, size: 48),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                top: 30,
                left: 16,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(0, 0, 0, 0.4),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _glassIcon(IconData icon) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.08)),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final String label;
  final String value;
  const _DetailChip(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: const Color.fromRGBO(255, 255, 255, 0.55),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  final String label;
  const _SpecChip(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.08)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}