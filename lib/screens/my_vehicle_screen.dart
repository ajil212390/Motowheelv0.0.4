import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../services/api_service.dart';
import 'marketplace_screen.dart' show CarDetailScreen;

class MyVehicleScreen extends StatefulWidget {
  const MyVehicleScreen({super.key});

  @override
  State<MyVehicleScreen> createState() => _MyVehicleScreenState();
}

class _MyVehicleScreenState extends State<MyVehicleScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _vehicles = [];

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  Future<void> _loadVehicles({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    if (!ApiService.isLoggedIn) {
      setState(() {
        _isLoading = false;
        _vehicles = [];
      });
      return;
    }

    final result = await ApiService.getVehiclesForUser(ApiService.currentUserId, forceRefresh: forceRefresh);
    if (!mounted) return;

    if (result.success) {
      final mapped = (result.data ?? []).map(_mapVehicle).toList();
      setState(() {
        _vehicles = mapped;
        _isLoading = false;
      });

      Future.microtask(() async {
        if (!mounted) return;
        for (final vehicle in mapped.take(15)) {
          final images = (vehicle['images'] as List<String>?) ?? <String>[];
          await _precacheVehicleImages(context, images);
        }
      });
    } else {
      setState(() {
        _error = result.message ?? 'Unable to load your vehicles.';
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic> _mapVehicle(Map<String, dynamic> raw) {
    final brand = raw['vehicleBrand']?['vehicleBrandName']?.toString() ?? '';
    final rawTitle = raw['vehicleTitle']?.toString() ?? '';
    final title = [brand, rawTitle].where((s) => s.isNotEmpty).join(' ').trim();

    final variant = raw['vehicleVariant']?['vehicleVariantName']?.toString() ?? '';
    final fuel = raw['vehicleFuel']?['vehicleFuelName']?.toString() ?? '';
    final transmission = raw['vehicleTransmission']?['vehicleTransmissionName']?.toString() ?? '';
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
      'description': description.isEmpty ? 'No additional description provided.' : description,
      'images': images,
      'specs': [
        raw['vehicleYear']?.toString() ?? '—',
        '${_formatThousands(kmValue)} km',
        if (location.isNotEmpty && location != '—') location,
      ],
    };
  }

  num _asNum(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _formatThousands(num value) {
    if (value < 1000) return value.toString();
    final whole = value.toInt();
    final abs = whole.abs();
    final string = abs.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < string.length; i++) {
      final position = string.length - i;
      buffer.write(string[i]);
      if (position > 1 && position % 3 == 1) buffer.write(',');
    }
    return (whole < 0 ? '-' : '') + buffer.toString();
  }

  String _formatIndianCurrency(num value) {
    final price = _formatThousands(value);
    return '₹$price';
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

    Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CarDetailScreen(car: car, showSellerInfo: false)),
    ).then((val) {
      if (val == true) {
        _loadVehicles(forceRefresh: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.maybePop(context),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(255, 255, 255, 0.07),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.1),
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'My Vehicles',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF11141C).withOpacity(0.85),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFF6B6B).withOpacity(0.35), width: 1),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.priority_high_rounded, color: Color(0xFFFF6B6B), size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _error!,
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
                  ),
                ),
              Expanded(
                child: _buildBody(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (!ApiService.isLoggedIn) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, color: Colors.white.withOpacity(0.5), size: 52),
            const SizedBox(height: 16),
            Text(
              'Please sign in to view your vehicles.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 16),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.pushNamed(context, '/login');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Text('Sign In', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      );
    }

    if (_isLoading) {
      return _loadingIndicator();
    }

    if (_vehicles.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.directions_car_rounded, color: Colors.white.withOpacity(0.35), size: 50),
            const SizedBox(height: 14),
            Text(
              'No vehicles found for your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 15),
            ),
            const SizedBox(height: 10),
            Text(
              'Add a vehicle from SELL VEHICLE to show it here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      itemCount: _vehicles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final car = _vehicles[index];
        final images = (car['images'] as List<dynamic>?)
            ?.map((e) => e?.toString() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(growable: false) ??
        <String>[];
        final thumbnail = images.isNotEmpty ? images.first : '';
        return GestureDetector(
          onTap: () => _openCarDetail(context, car),
          child: _carCard(
            title: car['title'] as String? ?? 'Untitled listing',
            price: car['price'] as String? ?? '₹0',
            subtitle: car['subtitle'] as String? ?? '',
            image: thumbnail,
            specs: List<String>.from(car['specs'] as List<dynamic>? ?? <String>[]),
          ),
        );
      },
    );
  }

  Widget _loadingIndicator() {
    return Shimmer.fromColors(
      period: const Duration(milliseconds: 700),
      baseColor: const Color(0xFF11141C),
      highlightColor: const Color(0xFF1F222A),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        itemCount: 5,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          child: Container(
            height: 120,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
      ),
    );
  }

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
                        children: specs.map((spec) {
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
}