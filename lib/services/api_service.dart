import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Simple result wrapper so screens don't need to know about
/// HTTP status codes / exceptions.
class ApiResult {
  final bool success;
  final String? message;
  final Map<String, dynamic>? data;

  ApiResult.success(this.data)
      : success = true,
        message = null;

  ApiResult.failure(this.message)
      : success = false,
        data = null;
}

/// Same idea as [ApiResult] but for endpoints that return a JSON
/// *array* at the top level (like /api/Vehicles) instead of an object.
class ApiListResult {
  final bool success;
  final String? message;
  final List<Map<String, dynamic>>? data;

  ApiListResult.success(this.data)
      : success = true,
        message = null;

  ApiListResult.failure(this.message)
      : success = false,
        data = null;
}

class ApiService {
  // ── Current logged-in user ─────────────────────────────────────
  static Map<String, dynamic>? _currentUser;
  static Map<int, int> _vehicleOwners = {};
  static final Map<int, Map<String, dynamic>> _vehicleUserCache = {};
  static const String _prefsKeyCurrentUser = 'motowheel_current_user';
  static const String _prefsKeyVehicleOwners = 'motowheel_vehicle_owners';

  /// The full user object returned by the login API.
  static Map<String, dynamic>? get currentUser => _currentUser;

  /// Convenience: the vehicleUserId of the logged-in user, or 0.
  static int get currentUserId {
    final rawId = _currentUser?['vehicleUserId'] ??
        _currentUser?['vehicleuserId'] ??
        _currentUser?['VehicleUserId'] ??
        _currentUser?['id'] ??
        _currentUser?['userId'];
    if (rawId is int) return rawId;
    if (rawId is String) return int.tryParse(rawId) ?? 0;
    if (rawId is double) return rawId.toInt();
    if (kDebugMode && _currentUser != null) {
      debugPrint('ApiService.currentUser missing recognized id field: $_currentUser');
    }
    return 0;
  }

  /// Convenience: the name of the logged-in user, or 'User'.
  static String get currentUserName {
    final rawName = _currentUser?['vehicleUserName'] ??
        _currentUser?['vehicleuserName'] ??
        _currentUser?['VehicleUserName'] ??
        _currentUser?['name'] ??
        _currentUser?['userName'];
    if (rawName != null && rawName.toString().trim().isNotEmpty) {
      return rawName.toString().trim();
    }
    return 'User';
  }

  /// Convenience: the user's location string from pincodeList.shortArea.
  static String get currentUserLocation {
    final vehicleUser = _currentUser;
    return computeLocationFromVehicleUser(vehicleUser as Map<String, dynamic>?);
  }

  /// Whether a user is currently persisted and logged in.
  static bool get isLoggedIn => currentUserId > 0;

  static int _parseUserId(dynamic rawId) {
    if (rawId is int) return rawId;
    if (rawId is String) return int.tryParse(rawId) ?? 0;
    if (rawId is double) return rawId.toInt();
    return 0;
  }

  static Map<String, dynamic>? resolveVehicleUser(Map<String, dynamic> raw) {
    final vehicleUser = raw['vehicleUser'];
    if (vehicleUser is Map<String, dynamic> && vehicleUser.isNotEmpty) {
      return mergeVehicleUserContext(vehicleUser, raw);
    }

    final vid = _parseUserId(raw['vehicleUserId']);
    if (vid > 0 && vid == currentUserId && currentUser != null) {
      return mergeVehicleUserContext(currentUser as Map<String, dynamic>?, raw);
    }

    if (vid > 0 && _vehicleUserCache.containsKey(vid)) {
      return mergeVehicleUserContext(_vehicleUserCache[vid], raw);
    }

    final vehicleId = _parseUserId(raw['vehicleId']);
    if (vehicleId > 0 && currentUser != null && _vehicleOwners[vehicleId] == currentUserId) {
      return mergeVehicleUserContext(currentUser as Map<String, dynamic>?, raw);
    }

    if (raw.isNotEmpty) {
      return mergeVehicleUserContext(null, raw);
    }

    return null;
  }

  static Map<String, dynamic> mergeVehicleUserContext(
    Map<String, dynamic>? vehicleUser,
    Map<String, dynamic>? raw,
  ) {
    final merged = <String, dynamic>{};

    if (raw != null) {
      raw.forEach((key, value) {
        merged[key.toString()] = value;
      });
    }

    if (vehicleUser != null) {
      vehicleUser.forEach((key, value) {
        final keyString = key.toString();
        final isEmpty = value == null ||
            (value is String && value.trim().isEmpty) ||
            (value is Iterable && value.isEmpty) ||
            (value is Map && value.isEmpty);
        if (!isEmpty) {
          merged[keyString] = value;
        }
      });
    }

    return merged;
  }

  static Map<String, dynamic>? normalizePincodeList(dynamic rawPincode) {
    if (rawPincode is Map<String, dynamic>) {
      return rawPincode;
    }
    if (rawPincode is List && rawPincode.isNotEmpty && rawPincode.first is Map<String, dynamic>) {
      return rawPincode.first as Map<String, dynamic>;
    }
    return null;
  }

  static bool shouldIncludeVehicleInList(Map<String, dynamic> raw) {
    return true;
  }

  static String computeLocationFromVehicleUser(Map<String, dynamic>? vehicleUser) {
    final pincodeList = normalizePincodeList(vehicleUser?['pincodeList']);

    String short = pincodeList?['shortArea']?.toString() ?? '';
    if (short.isEmpty) short = pincodeList?['shortarea']?.toString() ?? '';

    String district = pincodeList?['district']?.toString() ?? '';
    if (district.isEmpty) district = pincodeList?['District']?.toString() ?? '';

    String area = pincodeList?['area']?.toString() ?? '';
    if (area.isEmpty) area = pincodeList?['Area']?.toString() ?? '';

    if (short.isEmpty && area.isNotEmpty) short = area.replaceAll('|', ',');

    final sellerAddress = vehicleUser?['vehicleUserCompanyAddress']?.toString() ??
        vehicleUser?['vehicleuserAddress']?.toString() ??
        vehicleUser?['vehicleUserAddress']?.toString() ??
        vehicleUser?['address']?.toString() ??
        '';

    if (short.isEmpty) short = vehicleUser?['shortArea']?.toString() ?? '';
    if (short.isEmpty) short = vehicleUser?['shortarea']?.toString() ?? '';
    if (short.isEmpty) short = vehicleUser?['area']?.toString() ?? '';
    if (short.isEmpty) short = vehicleUser?['Area']?.toString() ?? '';
    if (short.isEmpty && area.isNotEmpty) short = area.replaceAll('|', ',');

    if (district.isEmpty) district = vehicleUser?['district']?.toString() ?? '';
    if (district.isEmpty) district = vehicleUser?['District']?.toString() ?? '';

    if (short.isNotEmpty) return short;
    if (district.isNotEmpty) return district;
    if (sellerAddress.isNotEmpty) return sellerAddress;
    return vehicleUser?['vehicleUserCompanyPincode']?.toString() ??
        vehicleUser?['vehicleuserCompanyPincode']?.toString() ??
        vehicleUser?['pincode']?.toString() ??
        '';
  }

  /// Reload the current user from SharedPreferences into memory.
  /// Can be called at any time to refresh the in-memory user state.
  static Future<void> refreshCurrentUserFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyCurrentUser);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _currentUser = decoded;
        } else {
          _currentUser = null;
        }
      } else {
        _currentUser = null;
      }
    } catch (_) {
      _currentUser = null;
    }
  }

  /// Load persisted user and vehicle owners. Call this once at app startup.
  static Future<void> init() async {
    try {
      // Restore user session
      await refreshCurrentUserFromPrefs();

      // Restore vehicle owner mappings
      final prefs = await SharedPreferences.getInstance();
      final ownersRaw = prefs.getString(_prefsKeyVehicleOwners);
      if (ownersRaw != null && ownersRaw.isNotEmpty) {
        final decoded = jsonDecode(ownersRaw);
        if (decoded is Map<String, dynamic>) {
          _vehicleOwners = decoded.map<int, int>((key, value) {
            return MapEntry(int.tryParse(key) ?? 0, _parseUserId(value));
          })..removeWhere((key, value) => key == 0 || value == 0);
        }
      }
    } catch (_) {
      // ignore errors, treat as not logged in
      _currentUser = null;
      _vehicleOwners = {};
    }
  }

  static Future<void> _persistCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_currentUser == null) {
        await prefs.remove(_prefsKeyCurrentUser);
      } else {
        await prefs.setString(_prefsKeyCurrentUser, jsonEncode(_currentUser));
      }
    } catch (_) {
      // ignore persistence errors
    }
  }

  static Future<void> _persistVehicleOwners() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKeyVehicleOwners, jsonEncode(
        _vehicleOwners.map((key, value) => MapEntry(key.toString(), value)),
      ));
    } catch (_) {
      // ignore persistence errors
    }
  }

  static Future<void> registerCreatedVehicle(int vehicleId) async {
    if (vehicleId <= 0 || currentUserId <= 0) return;
    _vehicleOwners[vehicleId] = currentUserId;
    await _persistVehicleOwners();
  }

  /// Clear current user (used for explicit logout)
  static Future<void> logout() async {
    _currentUser = null;
    await _persistCurrentUser();
  }

  // Simple in‑memory cache (valid for 5 minutes)
  static Map<String, dynamic>? _summaryCache;
  static DateTime? _summaryCacheTime;
  static List<Map<String, dynamic>>? _vehiclesCache;
  static DateTime? _vehiclesCacheTime;
  static const Duration _cacheDuration = Duration(minutes: 5);
  // NOTE: this is a plain http:// endpoint (not https).
  // On Android you must allow cleartext traffic or every request
  // here will fail silently with a SocketException / HandshakeException.
  // See the "Cleartext / HTTP note" at the bottom of this file for the fix.
  static const String _baseUrl = 'http://173.208.241.177/api/VehicleUsers';

  static Future<ApiResult> signup({
    required String phoneNumber,
    required String name,
    required String password,
    required String pincode,
    String associationName = '',
    String associationNumber = '',
    String otp = '',
    int isDirectCreate = 1,
  }) async {
    final uri = Uri.parse('$_baseUrl/signup');
    final payload = {
      'phoneNumber': phoneNumber,
      'otp': otp,
      'name': name,
      'password': password,
      'pincode': pincode,
      'associationName': associationName,
      'associationNumber': associationNumber,
      'isDirectCreate': isDirectCreate,
    };

    return _post(uri, payload);
  }

  static Future<ApiResult> login({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/login');
    final payload = {
      'vehicleUserName': username,
      'vehiclePassword': password,
    };

    final result = await _post(uri, payload);
    if (result.success && result.data != null) {
      // The login API returns { "token": "...", "user": { ...fields... } }.
      // Extract the nested user object so _currentUser contains the actual
      // user fields (vehicleUserId, etc.) at the top level.
      final raw = result.data!;
      if (raw['user'] is Map<String, dynamic>) {
        _currentUser = raw['user'] as Map<String, dynamic>;
      } else {
        // Fallback: use the response as-is (in case the API shape changes)
        _currentUser = raw;
      }
      await _persistCurrentUser();
      debugPrint('[LOGIN] _currentUser = $_currentUser');
      debugPrint('[LOGIN] currentUserId = $currentUserId');
    } else {
      debugPrint('[LOGIN] login failed or data is null. success=${result.success}, data=${result.data}, message=${result.message}');
    }
    return result;
  }

  // Dashboard summary and vehicle listings live under a different base
  // path (/api/Vehicles instead of /api/VehicleUsers).
  static const String _vehiclesBaseUrl = 'http://173.208.241.177/api/Vehicles';

  // Uploaded photos (thumbnails, gallery images) are served from the
  // plain host root, e.g. "uploads\31\xxx.jpg" -> this base + that path
  // with backslashes converted to forward slashes.
  static const String _mediaBaseUrl = 'http://173.208.241.177/';

  static Future<ApiResult> dashboardSummary({bool forceRefresh = false}) async {
    // Return cached summary if still valid
    if (!forceRefresh && _summaryCache != null && _summaryCacheTime != null && DateTime.now().difference(_summaryCacheTime!) < _cacheDuration) {
      return ApiResult.success(_summaryCache);
    }
    final uri = Uri.parse('$_vehiclesBaseUrl/dashboard/summary');
    final result = await _get(uri);
    if (result.success) {
      _summaryCache = result.data;
      _summaryCacheTime = DateTime.now();
    }
    return result;
  }


  // GET /api/Vehicles returns a JSON array of vehicle listings (not an
  // object), so this uses its own list-shaped handling rather than the
  // shared _get()/_handleResponse() helpers below, which assume a map.
  static Future<ApiListResult> getVehicles({bool forceRefresh = false}) async {
    // Return cached vehicles if still valid
    if (!forceRefresh && _vehiclesCache != null && _vehiclesCacheTime != null && DateTime.now().difference(_vehiclesCacheTime!) < _cacheDuration) {
      return ApiListResult.success(_vehiclesCache);
    }
    final uri = Uri.parse(_vehiclesBaseUrl);
    try {
      final response = await http
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 20));

      final ok = response.statusCode >= 200 && response.statusCode < 300;
      if (!ok) {
        return ApiListResult.failure('Request failed (${response.statusCode})');
      }

      dynamic decoded;
      try {
        decoded = response.body.isNotEmpty ? jsonDecode(response.body) : [];
      } catch (_) {
        return ApiListResult.failure('Could not read the server response.');
      }

      List<Map<String, dynamic>> vehicles = [];
      if (decoded is List) {
        vehicles = decoded.whereType<Map<String, dynamic>>().toList();
      } else if (decoded is Map<String, dynamic> && decoded['data'] is List) {
        vehicles = (decoded['data'] as List)
            .whereType<Map<String, dynamic>>()
            .toList();
      } else {
        return ApiListResult.failure('Unexpected response format from server.');
      }

      vehicles.removeWhere((vehicle) => !shouldIncludeVehicleInList(vehicle));

      // Cache result
      _vehiclesCache = vehicles;
      _vehiclesCacheTime = DateTime.now();
      return ApiListResult.success(vehicles);
    } catch (e) {
      return ApiListResult.failure('Could not reach the server. Please check '
          'your connection and try again.');
    }
  }

  static Future<ApiListResult> getVehiclesForUser(int userId, {bool forceRefresh = false}) async {
    if (userId <= 0) return ApiListResult.failure('Invalid user id.');
    final uri = Uri.parse('$_vehiclesBaseUrl/user/$userId');
    try {
      final response = await http
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 20));

      final ok = response.statusCode >= 200 && response.statusCode < 300;
      if (!ok) {
        return ApiListResult.failure('Request failed (${response.statusCode})');
      }

      dynamic decoded;
      try {
        decoded = response.body.isNotEmpty ? jsonDecode(response.body) : [];
      } catch (_) {
        return ApiListResult.failure('Could not read the server response.');
      }

      List<Map<String, dynamic>> vehicles = [];
      if (decoded is List) {
        vehicles = decoded.whereType<Map<String, dynamic>>().toList();
      } else if (decoded is Map<String, dynamic> && decoded['data'] is List) {
        vehicles = (decoded['data'] as List)
            .whereType<Map<String, dynamic>>()
            .toList();
      } else {
        return ApiListResult.failure('Unexpected response format from server.');
      }

      return ApiListResult.success(vehicles);
    } catch (e) {
      return ApiListResult.failure('Could not reach the server. Please check '
          'your connection and try again.');
    }
  }

  /// GET /api/Vehicles/{id} - fetch a single vehicle detail record.
  static Future<ApiResult> getVehicle(int vehicleId) async {
    final uri = Uri.parse('$_vehiclesBaseUrl/$vehicleId');
    try {
      final response = await http.get(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      if (kDebugMode) {
        try {
          print('getVehicle response: ${response.statusCode} ${response.body}');
        } catch (_) {}
      }
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiResult> deleteVehicle(int vehicleId) async {
    final uri = Uri.parse('$_vehiclesBaseUrl/$vehicleId');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  /// PUT /api/Vehicles/{id} as multipart/form-data – update an existing listing.
  static Future<ApiResult> updateVehicle({
    required int vehicleId,
    required Map<String, String> fields,
    Map<String, String> photos = const {},
  }) async {
    final uri = Uri.parse('$_vehiclesBaseUrl/$vehicleId');
    try {
      final request = http.MultipartRequest('PUT', uri);
      fields.forEach((k, v) => request.fields[k] = v);
      // Always include the vehicle id in fields
      request.fields['vehicleId'] = vehicleId.toString();
      request.fields['VehicleId'] = vehicleId.toString();
      // Include user id in all variants
      final userIdStr = currentUserId.toString();
      for (final field in [
        'vehicleUserId', 'VehicleUserId', 'vehicleuserId',
        'VehicleuserId', 'vehicleUserID', 'VehicleUserID',
      ]) {
        request.fields[field] = request.fields[field] ?? userIdStr;
      }
      for (final entry in photos.entries) {
        request.files.add(await http.MultipartFile.fromPath(entry.key, entry.value));
      }
      if (kDebugMode) {
        try {
          print('PUT vehicle $vehicleId fields: ${request.fields}');
          print('PUT vehicle $vehicleId files: ${request.files.map((f) => f.filename).toList()}');
        } catch (_) {}
      }
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (kDebugMode) {
        try { print('updateVehicle response: ${response.statusCode} ${response.body}'); } catch (_) {}
      }
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server. Please check your connection.');
    }
  }

  /// GET /api/VehicleUsers/{id} - fetch a single user record.
  static Future<ApiResult> getUser(int userId) async {
    final uri = Uri.parse('$_baseUrl/$userId');
    try {
      final response = await http.get(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      if (kDebugMode) {
        try { print('getUser response: ${response.statusCode} ${response.body}'); } catch (_) {}
      }
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<Map<String, dynamic>?> getVehicleUser(int userId) async {
    if (userId <= 0) return null;
    if (_vehicleUserCache.containsKey(userId)) {
      return _vehicleUserCache[userId];
    }

    final result = await getUser(userId);
    if (!result.success || result.data == null) return null;

    _vehicleUserCache[userId] = result.data!;
    return result.data!;
  }

  static Future<void> primeVehicleUserCacheForVehicles(
    List<Map<String, dynamic>> vehicles, {
    int maxCount = 15,
  }) async {
    final ids = vehicles
        .take(maxCount)
        .map((raw) => _parseUserId(raw['vehicleUserId']))
        .where((id) => id > 0)
        .where((id) => !_vehicleUserCache.containsKey(id))
        .toSet();

    if (ids.isEmpty) return;

    final futures = <Future<void>>[];
    for (final id in ids) {
      futures.add(getVehicleUser(id).then((_) {}));
      if (futures.length >= 8) {
        await Future.wait(futures);
        futures.clear();
      }
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }


  /// POST /api/Vehicles as multipart/form-data (matches the Swagger UI spec).
  /// [photos] is a map of field name → file path, e.g.
  ///   { 'thumbnail': '/path/to/thumb.jpg', 'photo1': '/path/to/p1.jpg' }
  static Future<ApiResult> postVehicle({
    required Map<String, String> fields,
    Map<String, String> photos = const {},
  }) async {
    final uri = Uri.parse(_vehiclesBaseUrl);
    try {
      final request = http.MultipartRequest('POST', uri);
      fields.forEach((k, v) => request.fields[k] = v);
      for (final entry in photos.entries) {
        request.files.add(await http.MultipartFile.fromPath(
          entry.key,
          entry.value,
        ));
      }
      // Ensure the current user id is always sent. Some server variants
      // expect `vehicleUserId` (lowerCamel) while others might accept
      // `VehicleUserId` — include both to be safe.
      final userIdStr = currentUserId.toString();
      final userIdFields = [
        'vehicleUserId',
        'VehicleUserId',
        'vehicleuserId',
        'VehicleuserId',
        'vehicleUserID',
        'VehicleUserID',
        'vehicleuserid',
        'vehicleuserid',
      ];
      for (final field in userIdFields) {
        request.fields[field] = request.fields[field] ?? userIdStr;
      }

      if (kDebugMode) {
        try {
          print('POSTING vehicle fields: ${request.fields}');
          print('POSTING vehicle files: ${request.files.map((f) => f.filename).toList()}');
        } catch (_) {}
      }
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (kDebugMode) {
        try {
          print('postVehicle response: ${response.statusCode} ${response.body}');
        } catch (_) {}
      }
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server. Please check your connection.');
    }
  }

  /// Generic GET that returns a JSON list – used for lookup tables.
  static Future<ApiListResult> _getList(Uri uri) async {
    try {
      final response = await http
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 20));
      final ok = response.statusCode >= 200 && response.statusCode < 300;
      if (!ok) return ApiListResult.failure('Request failed (${response.statusCode})');
      dynamic decoded;
      try { decoded = response.body.isNotEmpty ? jsonDecode(response.body) : []; } catch (_) { decoded = []; }
      if (decoded is List) return ApiListResult.success(decoded.whereType<Map<String, dynamic>>().toList());
      if (decoded is Map && decoded['data'] is List) return ApiListResult.success((decoded['data'] as List).whereType<Map<String, dynamic>>().toList());
      return ApiListResult.failure('Unexpected response format.');
    } catch (e) {
      return ApiListResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiListResult> getBrands() => _getList(Uri.parse('http://173.208.241.177/api/Vehicles/vehiclebrand'));
  static Future<ApiListResult> getModels(int brandId) => _getList(Uri.parse('http://173.208.241.177/api/Vehicles/vehiclemodel/$brandId'));
  static Future<ApiListResult> getVariants(int modelId) => _getList(Uri.parse('http://173.208.241.177/api/Vehicles/vehiclevariant/$modelId'));
  static Future<ApiListResult> getFuels() => _getList(Uri.parse('http://173.208.241.177/api/Vehicles/vehiclefuel'));
  static Future<ApiListResult> getTransmissions() => _getList(Uri.parse('http://173.208.241.177/api/Vehicles/vehicletransmission'));
  static Future<ApiListResult> getCategories() => _getList(Uri.parse('http://173.208.241.177/api/VehicleCategory'));

  // ── Admin: All Users ──────────────────────────────────────────────
  static Future<ApiListResult> getAllUsers() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleUsers'));

  static Future<ApiResult> updateUserAuthorization(int userId) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleUsers/update-authorization');
    return _post(uri, {'vehicleUserId': userId});
  }

  static Future<ApiResult> updateUserDeletedStatus(int userId) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleUsers/update-deletedstatus');
    return _post(uri, {'vehicleUserId': userId});
  }

  static Future<ApiResult> deleteUser(int userId) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleUsers/$userId');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiResult> updateUser(int userId, Map<String, dynamic> data) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleUsers/$userId');
    try {
      final response = await http.put(uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  // ── User support / contact flows ─────────────────────────────────
  static Future<ApiResult> submitContactMessage({
    required String subject,
    required String message,
    String? senderName,
  }) {
    final payload = <String, dynamic>{
      'vehicleMessageSenderName': senderName?.trim().isNotEmpty == true
          ? senderName!.trim()
          : 'MotorWheel User',
      'vehicleMessageSubject': subject.trim(),
      'vehicleMessageBody': message.trim(),
      'vehicleMessageDate': DateTime.now().toUtc().toIso8601String(),
      if (currentUserId > 0) 'vehicleUserId': currentUserId,
    };
    return _post(Uri.parse('http://173.208.241.177/api/VehicleMessage'), payload);
  }

  static Future<ApiResult> getLeadDashboard({int? userId}) async {
    final targetId = userId ?? currentUserId;
    if (targetId <= 0) {
      return ApiResult.failure('User id is required to load the lead dashboard.');
    }

    final uri = Uri.parse(
      'http://173.208.241.177/api/VehicleEnquiryFollowps/crm/dashboard/$targetId',
    );
    return _get(uri);
  }

  static Future<ApiListResult> getLeadFollowupHistory(int enquiryId) async {
    if (enquiryId <= 0) {
      return ApiListResult.failure('Invalid enquiry id.');
    }

    final uri = Uri.parse(
      'https://motorwheel.in/api/VehicleEnquiryFollowps/crm/leadfollowup/$enquiryId',
    );

    try {
      final response = await http
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        dynamic decoded;
        try {
          decoded = response.body.isNotEmpty ? jsonDecode(response.body) : {};
        } catch (_) {}

        String msg = 'Request failed (${response.statusCode})';
        if (decoded is Map && decoded['message'] != null) {
          msg = decoded['message'].toString();
        } else if (decoded is Map && decoded['error'] != null) {
          msg = decoded['error'].toString();
        }
        return ApiListResult.failure(msg);
      }

      dynamic decoded;
      try {
        decoded = response.body.isNotEmpty ? jsonDecode(response.body) : [];
      } catch (_) {
        return ApiListResult.failure('Could not read the server response.');
      }

      List<Map<String, dynamic>> history = [];
      if (decoded is List) {
        history = decoded.whereType<Map<String, dynamic>>().toList();
      } else if (decoded is Map<String, dynamic>) {
        if (decoded['data'] is List) {
          history = (decoded['data'] as List).whereType<Map<String, dynamic>>().toList();
        } else if (decoded['followups'] is List) {
          history = (decoded['followups'] as List).whereType<Map<String, dynamic>>().toList();
        } else if (decoded['result'] is List) {
          history = (decoded['result'] as List).whereType<Map<String, dynamic>>().toList();
        } else if (decoded['items'] is List) {
          history = (decoded['items'] as List).whereType<Map<String, dynamic>>().toList();
        }
      }

      return ApiListResult.success(history);
    } catch (e) {
      return ApiListResult.failure('Could not reach the server. Please check your connection and try again.');
    }
  }

  static Future<ApiResult> saveLeadFollowup({
    required int enquiryId,
    required int followupId,
    required String customerName,
    required String customerPhone,
    required String enquiryNotes,
    required String status,
    required String followupNotes,
    required DateTime followupDate,
    required DateTime? nextFollowupDate,
  }) async {
    final safeStatus = status.trim().isEmpty ? 'Interested' : status.trim();
    final payload = <String, dynamic>{
      'vehicleEnquiryFollowpEnquiryId': enquiryId,
      'vehicleEnquiryFollowpStatus': safeStatus,
      'vehicleEnquiryFollowpNextDate': nextFollowupDate?.toIso8601String() ?? followupDate.toIso8601String(),
      'vehicleEnquiryFollowpNotes': followupNotes.trim(),
    };

    if (followupId > 0) {
      payload['vehicleEnquiryFollowpId'] = followupId;
    }

    final uri = Uri.parse('http://173.208.241.177/api/VehicleEnquiryFollowps/addfollowup');

    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 20));

      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server. Please check your connection and try again.');
    }
  }

  static Future<ApiResult> submitLeadVehicleEnquiry({
    required String name,
    required String phone,
    required String enquiry,
  }) {
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = <String, dynamic>{
      'vehicleEnquiryId': 0,
      'enquirerName': name.trim(),
      'email': '',
      'phone': phone.trim(),
      'vehicleEnquiryMessage': enquiry.trim(),
      'enquiryDate': now,
      'vehicleEnquiryUserId': currentUserId,
      'vehicleEnquiryStatusId': 0,
      // Ensure new enquiries are classified as new leads for the dashboard
      'vehicleEnquiryStatus': 'NewLead',
      'leadType': 'New Lead',
    };
    return _post(Uri.parse('http://173.208.241.177/api/VehicleEnquiries'), payload);
  }

  static String _leadTypeFromStatus(String status) {
    final s = status.toLowerCase();
    if (s.contains('deal closed')) return 'Closed';
    if (s.contains('deal lost') || s.contains('not interested')) return 'Closed';
    if (s.contains('interested')) return 'Interested';
    return 'Converted';
  }

  static String _computeFollowupCategory(String status, DateTime? nextFollowupDate) {
    final normalized = status.toLowerCase();
    if (normalized.contains('deal closed') ||
        normalized.contains('deal lost') ||
        normalized.contains('not interested')) {
      return 'Closed';
    }

    if (nextFollowupDate == null) return 'Closed';

    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final nextOnly = DateTime(nextFollowupDate.year, nextFollowupDate.month, nextFollowupDate.day);

    if (nextOnly.isBefore(todayOnly)) return 'Overdue';
    if (nextOnly.isAtSameMomentAs(todayOnly)) return 'Today';
    return 'Upcoming';
  }

  // ── Admin: Messages ───────────────────────────────────────────────
  static Future<ApiListResult> getAllMessages() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleMessage'));

  // ── Admin: Enquiries ──────────────────────────────────────────────
  static Future<ApiListResult> getAllEnquiries() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleEnquiries'));

  static Future<ApiResult> deleteEnquiry(int id) async {
    final uri = Uri.parse('https://motorwheel.in/api/VehicleEnquiries/$id');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  // ── Admin: Vehicle Calls (Enquiry/Caller List) ────────────────────
  static Future<ApiListResult> getAllVehicleCalls() =>
      _getList(Uri.parse('http://173.208.241.177/api/Vehicles/allVehicleCalls'));

  // ── Admin: Renewals Summary ───────────────────────────────────────
  static Future<ApiResult> getRenewalsSummary() async {
    final uri = Uri.parse('http://173.208.241.177/api/Vehicles/docrenewals/summary');
    return _get(uri);
  }

  // ── Admin: Brand CRUD ─────────────────────────────────────────────
  static Future<ApiListResult> getBrandsAll() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleBrand'));

  static Future<ApiResult> createBrand(String name) =>
      _post(Uri.parse('http://173.208.241.177/api/VehicleBrand'),
          {'vehicleBrandName': name});

  static Future<ApiResult> updateBrand(int id, String name) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleBrand/$id');
    try {
      final response = await http.put(uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'vehicleBrandId': id, 'vehicleBrandName': name}),
      ).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiResult> deleteBrand(int id) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleBrand/$id');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  // ── Admin: Model CRUD ─────────────────────────────────────────────
  static Future<ApiListResult> getModelsAll() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleModel'));

  static Future<ApiResult> createModel(int brandId, String name) =>
      _post(Uri.parse('http://173.208.241.177/api/VehicleModel'),
          {'vehicleModelBrandId': brandId, 'vehicleModelName': name});

  static Future<ApiResult> updateModel(int id, int brandId, String name) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleModel/$id');
    try {
      final response = await http.put(uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'vehicleModelId': id, 'vehicleModelBrandId': brandId, 'vehicleModelName': name}),
      ).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiResult> deleteModel(int id) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleModel/$id');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  // ── Admin: Variant CRUD ───────────────────────────────────────────
  static Future<ApiListResult> getVariantsAll() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleVariant'));

  static Future<ApiResult> createVariant(int modelId, String name) =>
      _post(Uri.parse('http://173.208.241.177/api/VehicleVariant'),
          {'vehicleVariantModelId': modelId, 'vehicleVariantName': name});

  static Future<ApiResult> updateVariant(int id, int modelId, String name) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleVariant/$id');
    try {
      final response = await http.put(uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'vehicleVariantId': id, 'vehicleVariantModelId': modelId, 'vehicleVariantName': name}),
      ).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiResult> deleteVariant(int id) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleVariant/$id');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  // ── Admin: Category CRUD ──────────────────────────────────────────
  static Future<ApiListResult> getCategoriesAll() =>
      _getList(Uri.parse('http://173.208.241.177/api/VehicleCategory'));

  static Future<ApiResult> createCategory(String name) =>
      _post(Uri.parse('http://173.208.241.177/api/VehicleCategory'),
          {'vehicleCategoryName': name});

  static Future<ApiResult> updateCategory(int id, String name) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleCategory/$id');
    try {
      final response = await http.put(uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'vehicleCategoryId': id, 'vehicleCategoryName': name}),
      ).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  static Future<ApiResult> deleteCategory(int id) async {
    final uri = Uri.parse('http://173.208.241.177/api/VehicleCategory/$id');
    try {
      final response = await http.delete(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server.');
    }
  }

  // Turns a relative uploads path like "uploads\31\xxx.jpg" (as returned
  // in vehicleThumpnailPath / vehiclePhotoPath1..5) into a fully
  // qualified URL the app can load with Image.network.
  static String vehicleImageUrl(String relativePath) {
    if (relativePath.isEmpty) return '';
    final normalized = relativePath.replaceAll('\\', '/');
    final trimmed = normalized.startsWith('/')
        ? normalized.substring(1)
        : normalized;
    return '$_mediaBaseUrl$trimmed';
  }

  static Future<ApiResult> _get(Uri uri) async {
    try {
      final response = await http
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server. Please check '
          'your connection and try again.');
    }
  }

  static Future<ApiResult> _post(
      Uri uri, Map<String, dynamic> payload) async {
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } catch (e) {
      return ApiResult.failure('Could not reach the server. Please check '
          'your connection and try again.');
    }
  }

  static Future<ApiResult> resetPassword({
    required String phoneNumber,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$_baseUrl/reset-password');
    final payload = {
      'phoneNumber': phoneNumber,
      'newPassword': newPassword,
    };
    return _post(uri, payload);
  }

  static ApiResult _handleResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = response.body.isNotEmpty ? jsonDecode(response.body) : {};
    } catch (_) {
      decoded = response.body;
    }

    final ok = response.statusCode >= 200 && response.statusCode < 300;

    if (ok) {
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('success') && decoded['success'] == false) {
           return ApiResult.failure(decoded['message']?.toString() ?? 'Request failed');
        }
        if (decoded.containsKey('status') && decoded['status'].toString().toLowerCase() == 'error') {
           return ApiResult.failure(decoded['message']?.toString() ?? 'Request failed');
        }

        if (decoded['data'] is Map<String, dynamic>) {
          return ApiResult.success(decoded['data'] as Map<String, dynamic>);
        }
        return ApiResult.success(decoded);
      }
      return ApiResult.success(decoded is Map<String, dynamic> ? decoded : {});
    }

    String msg = 'Request failed (${response.statusCode})';
    if (decoded is Map) {
      if (decoded['message'] != null) {
        msg = decoded['message'].toString();
      } else if (decoded['error'] != null) {
        msg = decoded['error'].toString();
      }
    } else if (decoded is String && decoded.trim().isNotEmpty) {
      msg = decoded.trim();
      // Handle the case where the server returns a string but it's wrapped in quotes
      if (msg.startsWith('"') && msg.endsWith('"') && msg.length >= 2) {
         msg = msg.substring(1, msg.length - 1);
      }
    }
    return ApiResult.failure(msg);
  }
}

// ── Cleartext / HTTP note ──────────────────────────────────────────
// The API above is served over plain http://, not https://. Both
// Android and iOS block plain HTTP by default in release builds.
//
// Android: add a network security config that allows this one host
// (better than allowing all cleartext traffic app-wide):
//
// android/app/src/main/res/xml/network_security_config.xml
// <?xml version="1.0" encoding="utf-8"?>
// <network-security-config>
//   <domain-config cleartextTrafficPermitted="true">
//     <domain includeSubdomains="false">173.208.241.177</domain>
//   </domain-config>
// </network-security-config>
//
// then reference it in android/app/src/main/AndroidManifest.xml inside
// <application ...>:
//   android:networkSecurityConfig="@xml/network_security_config"
//
// iOS: add an App Transport Security exception for this IP in
// ios/Runner/Info.plist:
// <key>NSAppTransportSecurity</key>
// <dict>
//   <key>NSExceptionDomains</key>
//   <dict>
//     <key>173.208.241.177</key>
//     <dict>
//       <key>NSExceptionAllowsInsecureHTTPLoads</key>
//       <true/>
//     </dict>
//   </dict>
// </dict>
//
// Also add http: ^1.2.0 (or latest) to pubspec.yaml dependencies if it
// isn't already there.