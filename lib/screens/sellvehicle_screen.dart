import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shimmer/shimmer.dart';
import '../services/api_service.dart';
import '../widgets/motorwheel_logo.dart';
import '../widgets/app_alerts.dart';

// ── Helpers ────────────────────────────────────────────────────────────────
class _DropdownItem {
  final int id;
  final String name;
  const _DropdownItem(this.id, this.name);
}

class SellVehicleScreen extends StatefulWidget {
  const SellVehicleScreen({super.key});

  @override
  State<SellVehicleScreen> createState() => _SellVehicleScreenState();
}

class _SellVehicleScreenState extends State<SellVehicleScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;
  bool _loadingLookups = true;

  // ── Text controllers ────────────────────────────────────────────
  final _titleCtrl = TextEditingController();
  final _garageNoteCtrl = TextEditingController();
  final _salesValueCtrl = TextEditingController();
  final _kmDrivenCtrl = TextEditingController();
  final _yearCtrl = TextEditingController();
  final _noOfOwnersCtrl = TextEditingController();

  // ── Lookup lists ────────────────────────────────────────────────
  List<_DropdownItem> _brands = [];
  List<_DropdownItem> _models = [];
  List<_DropdownItem> _variants = [];
  List<_DropdownItem> _fuels = [];
  List<_DropdownItem> _transmissions = [];
  List<_DropdownItem> _categories = [];

  // ── Selected IDs ────────────────────────────────────────────────
  int? _selectedCategoryId;
  int? _selectedBrandId;
  int? _selectedModelId;
  int? _selectedVariantId;
  int? _selectedFuelId;
  int? _selectedTransmissionId;

  int _currentStep = 0;

  // ── Date fields ─────────────────────────────────────────────────
  DateTime? _insuranceExpiryDate;

  // ── Images ──────────────────────────────────────────────────────
  File? _thumbnail;
  final List<File?> _photos = List.filled(5, null);
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  @override
  void dispose() {
    for (final c in [
      _titleCtrl, _garageNoteCtrl, _salesValueCtrl,
      _kmDrivenCtrl, _yearCtrl, _noOfOwnersCtrl,
    ]) { c.dispose(); }
    super.dispose();
  }

  // ── Load all lookup tables in parallel ─────────────────────────
  Future<void> _loadLookups() async {
    setState(() => _loadingLookups = true);
    final results = await Future.wait([
      ApiService.getBrands(),
      ApiService.getFuels(),
      ApiService.getTransmissions(),
      ApiService.getCategories(),
    ]);
    if (!mounted) return;
    setState(() {
      _brands = _toItems(results[0].data, 'vehicleBrandId', 'vehicleBrandName');
      _fuels = _toItems(results[1].data, 'vehicleFuelId', 'vehicleFuelName');
      _transmissions = _toItems(results[2].data, 'vehicleTransmissionId', 'vehicleTransmissionName');
      _categories = _toItems(results[3].data, 'vehicleCategoryId', 'vehicleCategoryName');
      _loadingLookups = false;
    });
  }

  List<_DropdownItem> _toItems(List<Map<String, dynamic>>? data, String idKey, String nameKey) {
    if (data == null) return [];
    return data
        .where((e) => e[idKey] != null && e[nameKey] != null)
        .map((e) => _DropdownItem(e[idKey] as int, e[nameKey].toString()))
        .toList();
  }

  Future<void> _onBrandChanged(int? brandId) async {
    setState(() {
      _selectedBrandId = brandId;
      _selectedModelId = null;
      _selectedVariantId = null;
      _models = [];
      _variants = [];
    });
    if (brandId == null) return;
    final res = await ApiService.getModels(brandId);
    if (!mounted) return;
    setState(() {
      _models = _toItems(res.data, 'vehicleModelId', 'vehicleModelName');
    });
  }

  Future<void> _onModelChanged(int? modelId) async {
    setState(() {
      _selectedModelId = modelId;
      _selectedVariantId = null;
      _variants = [];
    });
    if (modelId == null) return;
    final res = await ApiService.getVariants(modelId);
    if (!mounted) return;
    setState(() {
      _variants = _toItems(res.data, 'vehicleVariantId', 'vehicleVariantName');
    });
  }

  // ── Image picker ────────────────────────────────────────────────
  Future<void> _pickImage({required ImageSource source, required bool isThumbnail, int photoIndex = 0}) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 80,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isThumbnail) {
        _thumbnail = File(picked.path);
      } else {
        _photos[photoIndex] = File(picked.path);
      }
    });
  }

  Future<void> _showPhotoOptions({required bool isThumbnail, int photoIndex = 0, File? file}) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1F222A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Text(
                'Select Photo',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: Colors.white70),
              title: const Text('Take Photo', style: TextStyle(color: Colors.white, fontSize: 16)),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: Colors.white70),
              title: const Text('Choose from Gallery', style: TextStyle(color: Colors.white, fontSize: 16)),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (file != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
                title: const Text('Remove Photo', style: TextStyle(color: Colors.white, fontSize: 16)),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );

    if (action == null) return;
    if (action == 'remove') {
      setState(() {
        if (isThumbnail) {
          _thumbnail = null;
        } else {
          _photos[photoIndex] = null;
        }
      });
      return;
    }

    if (action == 'camera') {
      await _pickImage(source: ImageSource.camera, isThumbnail: isThumbnail, photoIndex: photoIndex);
    } else if (action == 'gallery') {
      await _pickImage(source: ImageSource.gallery, isThumbnail: isThumbnail, photoIndex: photoIndex);
    }
  }

  // ── Date picker helper ──────────────────────────────────────────
  Future<DateTime?> _pickDate(DateTime? initial) async {
    return showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2035),
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF3B82F6),
            onPrimary: Colors.white,
            surface: Color(0xFF1F222A), // Dark surface for date picker
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
  }

  // ── Submit ──────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // Guard: ensure the user is authenticated before submitting
    if (ApiService.currentUserId <= 0) {
      await ApiService.refreshCurrentUserFromPrefs();
    }
    if (ApiService.currentUserId <= 0) {
      showAppSnack(context, 'You must be logged in to sell a vehicle. Please log in and try again.');
      return;
    }

    setState(() => _isSubmitting = true);

    final fields = <String, String>{
      'vehicleId': '0',
      'vehicleUserId': ApiService.currentUserId.toString(),
      'vehicleCategoryId': _selectedCategoryId?.toString() ?? '0',
      'vehicleBrandId': _selectedBrandId?.toString() ?? '0',
      'vehicleModelId': _selectedModelId?.toString() ?? '0',
      'vehicleVariantId': _selectedVariantId?.toString() ?? '0',
      'vehicleFuelId': _selectedFuelId?.toString() ?? '0',
      'vehicleTransmissionId': _selectedTransmissionId?.toString() ?? '0',
      'vehicleYear': _yearCtrl.text.trim().isEmpty ? '0' : _yearCtrl.text.trim(),
      'vehicleNoOfOwners': _noOfOwnersCtrl.text.trim().isEmpty ? '0' : _noOfOwnersCtrl.text.trim(),
      'vehicleKmdriven': _kmDrivenCtrl.text.trim().isEmpty ? '0' : _kmDrivenCtrl.text.trim(),
      'vehicleSalesValue': _salesValueCtrl.text.trim().isEmpty ? '0' : _salesValueCtrl.text.trim(),
      'vehicleTitle': _titleCtrl.text.trim(),
      'vehicleGarageNote': _garageNoteCtrl.text.trim(),
      if (_insuranceExpiryDate != null) 'vehicleInsuranceExpiryDate': _insuranceExpiryDate!.toIso8601String(),
    };

    final photos = <String, String>{};
    if (_thumbnail != null) {
      photos['thumpnail'] = _thumbnail!.path;
      photos['Thumpnail'] = _thumbnail!.path;
      photos['vehicleThumpnail'] = _thumbnail!.path;
      photos['VehicleThumpnail'] = _thumbnail!.path;
      photos['thumbnail'] = _thumbnail!.path;
      photos['vehicleThumbnail'] = _thumbnail!.path;
    }
    for (int i = 0; i < _photos.length; i++) {
      if (_photos[i] != null) {
        photos['photo${i + 1}'] = _photos[i]!.path;
        photos['Photo${i + 1}'] = _photos[i]!.path;
        photos['vehiclePhoto${i + 1}'] = _photos[i]!.path;
        photos['VehiclePhoto${i + 1}'] = _photos[i]!.path;
      }
    }
    // As a fallback for the first photo, some APIs use "vehiclePhoto" without the number
    if (_photos.isNotEmpty && _photos[0] != null) {
      photos['photo'] = _photos[0]!.path;
      photos['Photo'] = _photos[0]!.path;
      photos['vehiclePhoto'] = _photos[0]!.path;
      photos['VehiclePhoto'] = _photos[0]!.path;
    }
    final result = await ApiService.postVehicle(fields: fields, photos: photos);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success) {
      // After a successful POST, verify the server associated the vehicle
      // with the current user by fetching the created vehicle by id.
      try {
        final createdId = (result.data?['vehicleId'] is int) ? result.data!['vehicleId'] as int : int.tryParse(result.data?['vehicleId']?.toString() ?? '') ?? 0;
        if (createdId > 0) {
          await ApiService.registerCreatedVehicle(createdId);
          final verify = await ApiService.getVehicle(createdId);
          if (verify.success && verify.data != null) {
            final v = verify.data!;
            final associatedId = v['vehicleUserId'] is int ? v['vehicleUserId'] as int : int.tryParse(v['vehicleUserId']?.toString() ?? '') ?? 0;
            if (associatedId == 0) {
              debugPrint('Vehicle $createdId created with vehicleUserId=0; using local fallback');
            }
          }
        }
      } catch (_) {}

      showAppSnack(context, 'Vehicle listed successfully! ', isError: false);
      Navigator.pop(context, true);
    } else {
      showAppSnack(context, result.message ?? 'Failed to submit. Please try again.');
    }
  }

  // ════════════════════════════════════════════════════════════════
  // BUILD
  // ════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black, // True black background
        appBar: AppBar(
          backgroundColor: Colors.black, // Solid black app bar for contrast
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: const MotorWheelLogo(
            textColor: Colors.white,
            blueColor: Color(0xFF2979FF),
            fontSize: 18,
          ),
          centerTitle: false,
        ),
        body: _loadingLookups
            ? _buildSkeletonLoading()
            : Form(
                key: _formKey,
                child: Theme(
                  data: Theme.of(context).copyWith(
                    canvasColor: Colors.black, // Stepper background
                    colorScheme: const ColorScheme.dark(
                      primary: Color(0xFF3B82F6),
                      surface: Colors.black,
                      onSurface: Colors.white,
                    ),
                    textTheme: const TextTheme(
                      bodyLarge: TextStyle(color: Colors.white),
                      bodyMedium: TextStyle(color: Colors.white),
                    ),
                  ),
                  child: Stepper(
                    currentStep: _currentStep,
                    type: StepperType.vertical,
                    physics: const BouncingScrollPhysics(),
                    onStepTapped: (step) => setState(() => _currentStep = step),
                    onStepContinue: () {
                      if (_currentStep == 0) {
                        if (_titleCtrl.text.trim().isEmpty || _yearCtrl.text.trim().isEmpty) {
                          showAppSnack(context, 'Please fill all mandatory fields');
                          return;
                        }
                      } else if (_currentStep == 2) {
                        if (_salesValueCtrl.text.trim().isEmpty) {
                          showAppSnack(context, 'Please fill all mandatory fields');
                          return;
                        }
                      }

                      if (_currentStep < 3) {
                        setState(() => _currentStep += 1);
                      } else {
                        _submit();
                      }
                    },
                    onStepCancel: () {
                      if (_currentStep > 0) {
                        setState(() => _currentStep -= 1);
                      }
                    },
                    controlsBuilder: (context, details) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 24.0, bottom: 24.0),
                        child: Row(
                          children: [
                            if (_currentStep > 0) ...[
                              Expanded(
                                child: TextButton(
                                  onPressed: _isSubmitting ? null : details.onStepCancel,
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: const BorderSide(color: Colors.white24)),
                                  ),
                                  child: const Text('Back', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _isSubmitting ? null : details.onStepContinue,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF3B82F6),
                                  disabledBackgroundColor: const Color(0xFF3B82F6).withOpacity(0.5),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: _isSubmitting && _currentStep == 3
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                      )
                                    : Text(
                                        _currentStep == 3 ? 'Submit' : 'Next',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    steps: [
                      Step(
                        title: const Text('Basic Information', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 0,
                        state: _currentStep > 0 ? StepState.complete : StepState.indexed,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _inputField(
                                controller: _titleCtrl,
                                label: 'Vehicle Title',
                                hint: 'e.g. Maruti Swift VXI 2019',
                                icon: Icons.title_rounded,
                                required: true,
                              ),
                              _searchableDropdown(
                                label: 'Category',
                                items: _categories,
                                value: _selectedCategoryId,
                                onChanged: (v) => setState(() => _selectedCategoryId = v),
                                icon: Icons.category_rounded,
                              ),
                              _inputField(
                                controller: _yearCtrl,
                                label: 'Year',
                                hint: 'e.g. 2020',
                                icon: Icons.calendar_today_rounded,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                maxLength: 4,
                                required: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Step(
                        title: const Text('Specifications', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 1,
                        state: _currentStep > 1 ? StepState.complete : StepState.indexed,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _searchableDropdown(
                                label: 'Brand',
                                items: _brands,
                                value: _selectedBrandId,
                                onChanged: (v) => _onBrandChanged(v),
                                icon: Icons.directions_car_rounded,
                              ),
                              _searchableDropdown(
                                label: 'Model',
                                items: _models,
                                value: _selectedModelId,
                                onChanged: _models.isEmpty ? null : (v) => _onModelChanged(v),
                                hint: _selectedBrandId == null ? 'Select brand first' : 'Search model...',
                                icon: Icons.car_repair_rounded,
                              ),
                              _searchableDropdown(
                                label: 'Variant',
                                items: _variants,
                                value: _selectedVariantId,
                                onChanged: _variants.isEmpty ? null : (v) => setState(() => _selectedVariantId = v),
                                hint: _selectedModelId == null ? 'Select model first' : 'Search variant...',
                                icon: Icons.tune_rounded,
                              ),
                              _searchableDropdown(
                                label: 'Fuel',
                                items: _fuels,
                                value: _selectedFuelId,
                                onChanged: (v) => setState(() => _selectedFuelId = v),
                                icon: Icons.local_gas_station_rounded,
                              ),
                              _searchableDropdown(
                                label: 'Transmission',
                                items: _transmissions,
                                value: _selectedTransmissionId,
                                onChanged: (v) => setState(() => _selectedTransmissionId = v),
                                icon: Icons.settings_rounded,
                              ),
                              _inputField(
                                controller: _kmDrivenCtrl,
                                label: 'KM Driven',
                                hint: 'e.g. 45000',
                                icon: Icons.speed_rounded,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              ),
                              _inputField(
                                controller: _noOfOwnersCtrl,
                                label: 'No. of Owners',
                                hint: 'e.g. 1',
                                icon: Icons.person_rounded,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                maxLength: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Step(
                        title: const Text('Pricing & Notes', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 2,
                        state: _currentStep > 2 ? StepState.complete : StepState.indexed,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _inputField(
                                controller: _salesValueCtrl,
                                label: 'Asking Price (₹)',
                                hint: 'e.g. 350000',
                                icon: Icons.currency_rupee_rounded,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                required: true,
                              ),
                              _inputField(
                                controller: _garageNoteCtrl,
                                label: 'More details',
                                hint: 'Any notes about the vehicle condition…',
                                icon: Icons.note_alt_rounded,
                                maxLines: 3,
                              ),
                              _datePicker('Insurance Expiry Date', _insuranceExpiryDate, (d) => _insuranceExpiryDate = d),
                            ],
                          ),
                        ),
                      ),
                      Step(
                        title: const Text('Photos', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 3,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: _photoGrid(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ── Shimmer Loading Skeleton ──────────────────────────────────────
  Widget _buildSkeletonLoading() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF1F222A), // Solid dark grey base
      highlightColor: const Color(0xFF2E3239), // Lighter highlight
      child: ListView.builder(
        padding: const EdgeInsets.all(24),
        itemCount: 4, // 4 sections approx
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: 32),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 150, height: 20, color: Colors.white),
                    const SizedBox(height: 16),
                    Container(
                      height: 60,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 60,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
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

  // ── Photo grid ──────────────────────────────────────────────────
  Widget _photoGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thumbnail
        GestureDetector(
          onTap: () => _showPhotoOptions(isThumbnail: true, file: _thumbnail),
          child: _photoSlot(_thumbnail, 'Thumbnail (Cover Photo)', isLarge: true),
        ),
        const SizedBox(height: 10),
        // 5 additional photos in a 3-column grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 5,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1,
          ),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => _showPhotoOptions(isThumbnail: false, photoIndex: i, file: _photos[i]),
            child: _photoSlot(_photos[i], 'Photo ${i + 1}'),
          ),
        ),
      ],
    );
  }

  Widget _photoSlot(File? file, String label, {bool isLarge = false}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: isLarge ? double.infinity : null,
        height: isLarge ? 160 : null,
        decoration: BoxDecoration(
          color: const Color(0xFF1F222A), // Solid dark grey background
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: file != null ? const Color(0xFF3B82F6) : Colors.white.withOpacity(0.15),
            width: file != null ? 2 : 1.5,
          ),
        ),
        child: file != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(file, fit: BoxFit.cover),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_photo_alternate_rounded,
                      color: Colors.white54, size: isLarge ? 40 : 28),
                  if (isLarge) ...[
                    const SizedBox(height: 10),
                    Text(label,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                  ]
                ],
              ),
      ),
    );
  }

  // ── Input field helper ──────────────────────────────────────────
  Widget _inputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
    int? maxLength,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        maxLines: maxLines,
        maxLength: maxLength,
        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
        cursorColor: const Color(0xFF3B82F6),
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          labelStyle: const TextStyle(color: Colors.white, fontSize: 14),
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
          prefixIcon: Icon(icon, color: Colors.white, size: 22),
          filled: true,
          fillColor: const Color(0xFF1F222A), // Solid dark grey background for high contrast
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
          ),
          counterText: '',
          contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        ),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
      ),
    );
  }

  // ── Custom Searchable Dropdown Helper ───────────────────────────
  Widget _searchableDropdown({
    required String label,
    required List<_DropdownItem> items,
    required int? value,
    required ValueChanged<int?>? onChanged,
    required IconData icon,
    String? hint,
  }) {
    // Find selected item text
    final selectedItemText = value != null 
        ? items.firstWhere((e) => e.id == value, orElse: () => const _DropdownItem(0, '')).name 
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: (onChanged != null) 
            ? () => _showSearchBottomSheet(label, items, value, onChanged)
            : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: const Color(0xFF1F222A), // Solid dark grey background
              border: Border.all(color: Colors.transparent),
            ),
            child: Row(
              children: [
                Icon(icon, color: Colors.white54, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        selectedItemText != null && selectedItemText.isNotEmpty 
                            ? selectedItemText 
                            : (hint ?? 'Select $label'),
                        style: TextStyle(
                          color: selectedItemText != null && selectedItemText.isNotEmpty 
                              ? Colors.white 
                              : Colors.white38,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Bottom Sheet for Searching ──────────────────────────────────
  void _showSearchBottomSheet(String title, List<_DropdownItem> items, int? currentValue, ValueChanged<int?> onChanged) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Allows sheet to take up more space
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _SearchBottomSheet(
          title: title,
          items: items,
          currentValue: currentValue,
          onSelected: (val) {
            onChanged(val);
            Navigator.pop(ctx);
          },
        );
      },
    );
  }

  // ── Date Picker UI ──────────────────────────────────────────────
  Widget _datePicker(String label, DateTime? value, void Function(DateTime) onPicked) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: () async {
          final d = await _pickDate(value);
          if (d != null) setState(() => onPicked(d));
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: const BoxDecoration(color: Color(0xFF1F222A)), // Solid dark grey
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: Colors.white54, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        value != null
                            ? '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}'
                            : 'Tap to select',
                        style: TextStyle(
                          color: value != null ? Colors.white : Colors.white38,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Search Bottom Sheet StatefulWidget ────────────────────────────
class _SearchBottomSheet extends StatefulWidget {
  final String title;
  final List<_DropdownItem> items;
  final int? currentValue;
  final ValueChanged<int> onSelected;

  const _SearchBottomSheet({
    required this.title,
    required this.items,
    required this.currentValue,
    required this.onSelected,
  });

  @override
  State<_SearchBottomSheet> createState() => _SearchBottomSheetState();
}

class _SearchBottomSheetState extends State<_SearchBottomSheet> {
  late List<_DropdownItem> _filteredItems;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredItems = widget.items;
  }

  void _filter(String query) {
    setState(() {
      if (query.trim().isEmpty) {
        _filteredItems = widget.items;
      } else {
        _filteredItems = widget.items
            .where((item) => item.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Draggable bottom sheet with a max height of 85% of screen
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Color(0xFF11141C), // Deep dark modal background
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Title
          Text('Select ${widget.title}', 
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _filter,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: InputDecoration(
                hintText: 'Search...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF1F222A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10, thickness: 1),
          // List View
          Expanded(
            child: _filteredItems.isEmpty
                ? const Center(
                    child: Text('No results found', 
                        style: TextStyle(color: Colors.white54, fontSize: 16)),
                  )
                : ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: _filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = _filteredItems[index];
                      final isSelected = item.id == widget.currentValue;
                      return ListTile(
                        onTap: () => widget.onSelected(item.id),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                        title: Text(
                          item.name,
                          style: TextStyle(
                            color: isSelected ? const Color(0xFF3B82F6) : Colors.white,
                            fontSize: 16,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                        trailing: isSelected 
                            ? const Icon(Icons.check_circle_rounded, color: Color(0xFF3B82F6))
                            : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

