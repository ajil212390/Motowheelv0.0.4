import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../services/api_service.dart';
import '../widgets/motorwheel_logo.dart';
import '../widgets/app_alerts.dart';

class _DropdownItem {
  final int id;
  final String name;
  const _DropdownItem(this.id, this.name);
}

class EditVehicleScreen extends StatefulWidget {
  final Map<String, dynamic> vehicle;
  const EditVehicleScreen({super.key, required this.vehicle});

  @override
  State<EditVehicleScreen> createState() => _EditVehicleScreenState();
}

class _EditVehicleScreenState extends State<EditVehicleScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;
  bool _loadingLookups = true;

  late final TextEditingController _titleCtrl;
  late final TextEditingController _garageNoteCtrl;
  late final TextEditingController _salesValueCtrl;
  late final TextEditingController _kmDrivenCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _noOfOwnersCtrl;

  List<_DropdownItem> _brands = [];
  List<_DropdownItem> _models = [];
  List<_DropdownItem> _variants = [];
  List<_DropdownItem> _fuels = [];
  List<_DropdownItem> _transmissions = [];
  List<_DropdownItem> _categories = [];

  int? _selectedCategoryId;
  int? _selectedBrandId;
  int? _selectedModelId;
  int? _selectedVariantId;
  int? _selectedFuelId;
  int? _selectedTransmissionId;

  int _currentStep = 0;

  List<String> _existingImages = [];
  File? _newThumbnail;
  final List<File?> _newPhotos = List.filled(5, null);
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final v = widget.vehicle;
    _titleCtrl = TextEditingController(text: v['title'] as String? ?? '');
    _garageNoteCtrl = TextEditingController(
        text: (v['description'] as String? ?? '').replaceAll('No additional description provided.', '').trim());
    final priceVal = v['priceValue'];
    _salesValueCtrl = TextEditingController(
        text: (priceVal is num && priceVal != 0) ? priceVal.toStringAsFixed(0) : '');
    _kmDrivenCtrl = TextEditingController(text: (v['kmDriven'] as String? ?? '').replaceAll(',', ''));
    _yearCtrl = TextEditingController(text: v['year'] as String? ?? '');
    _noOfOwnersCtrl = TextEditingController(text: v['owners'] as String? ?? '');
    _existingImages = List<String>.from(v['images'] as List? ?? []);
    _loadLookups();
  }

  @override
  void dispose() {
    for (final c in [_titleCtrl, _garageNoteCtrl, _salesValueCtrl, _kmDrivenCtrl, _yearCtrl, _noOfOwnersCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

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
    // Preselect current values now that lookups are loaded, then chain-load models/variants.
    _preselectFromVehicle();
  }

  Future<void> _preselectFromVehicle() async {
    final v = widget.vehicle;
    final catId = _asIntOrNull(v['vehicleCategoryId'] ?? v['categoryId']);
    final brandId = _asIntOrNull(v['vehicleBrandId'] ?? v['brandId']);
    final fuelId = _asIntOrNull(v['vehicleFuelId'] ?? v['fuelId']);
    final transId = _asIntOrNull(v['vehicleTransmissionId'] ?? v['transmissionId']);
    final modelId = _asIntOrNull(v['vehicleModelId'] ?? v['modelId']);
    final variantId = _asIntOrNull(v['vehicleVariantId'] ?? v['variantId']);

    setState(() {
      _selectedCategoryId = catId;
      _selectedFuelId = fuelId;
      _selectedTransmissionId = transId;
      _selectedBrandId = brandId;
    });

    if (brandId != null) {
      final res = await ApiService.getModels(brandId);
      if (!mounted) return;
      setState(() {
        _models = _toItems(res.data, 'vehicleModelId', 'vehicleModelName');
        _selectedModelId = modelId;
      });
      if (modelId != null) {
        final vres = await ApiService.getVariants(modelId);
        if (!mounted) return;
        setState(() {
          _variants = _toItems(vres.data, 'vehicleVariantId', 'vehicleVariantName');
          _selectedVariantId = variantId;
        });
      }
    }
  }

  int? _asIntOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value == 0 ? null : value;
    return int.tryParse(value.toString());
  }

  List<_DropdownItem> _toItems(List<Map<String, dynamic>>? data, String idKey, String nameKey) {
    if (data == null) return [];
    return data
        .where((e) => e[idKey] != null && e[nameKey] != null)
        .map((e) => _DropdownItem(
            e[idKey] is int ? e[idKey] as int : int.tryParse(e[idKey].toString()) ?? 0,
            e[nameKey].toString()))
        .where((d) => d.id != 0)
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
    setState(() => _models = _toItems(res.data, 'vehicleModelId', 'vehicleModelName'));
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
    setState(() => _variants = _toItems(res.data, 'vehicleVariantId', 'vehicleVariantName'));
  }

  Future<void> _pickImage({required ImageSource source, required bool isThumbnail, int photoIndex = 0}) async {
    final picked = await _picker.pickImage(source: source, imageQuality: 80);
    if (picked == null || !mounted) return;
    setState(() {
      if (isThumbnail) {
        _newThumbnail = File(picked.path);
      } else {
        _newPhotos[photoIndex] = File(picked.path);
      }
    });
  }

  Future<void> _showPhotoOptions({required bool isThumbnail, int photoIndex = 0, File? file, bool hasExisting = false}) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1F222A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Wrap(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Text('Select Photo', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_rounded, color: Colors.white70),
            title: const Text('Take Photo', style: TextStyle(color: Colors.white, fontSize: 16)),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded, color: Colors.white70),
            title: const Text('Choose from Gallery', style: TextStyle(color: Colors.white, fontSize: 16)),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          if (file != null || hasExisting)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
              title: const Text('Remove Photo', style: TextStyle(color: Colors.white, fontSize: 16)),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          const SizedBox(height: 16),
        ]),
      ),
    );
    if (action == null) return;
    if (action == 'remove') {
      setState(() {
        if (isThumbnail) { _newThumbnail = null; } else { _newPhotos[photoIndex] = null; }
      });
      return;
    }
    await _pickImage(source: action == 'camera' ? ImageSource.camera : ImageSource.gallery, isThumbnail: isThumbnail, photoIndex: photoIndex);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final vehicleId = _asInt(widget.vehicle['id']);
    if (vehicleId <= 0) { showAppSnack(context, 'Invalid vehicle ID.'); return; }
    setState(() => _isSubmitting = true);
    final fields = <String, String>{
      'vehicleId': vehicleId.toString(),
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
    };
    final photos = <String, String>{};
    if (_newThumbnail != null) {
      photos['thumpnail'] = _newThumbnail!.path;
      photos['Thumpnail'] = _newThumbnail!.path;
      photos['vehicleThumpnail'] = _newThumbnail!.path;
      photos['thumbnail'] = _newThumbnail!.path;
    }
    for (int i = 0; i < _newPhotos.length; i++) {
      if (_newPhotos[i] != null) {
        photos['photo${i + 1}'] = _newPhotos[i]!.path;
        photos['Photo${i + 1}'] = _newPhotos[i]!.path;
        photos['vehiclePhoto${i + 1}'] = _newPhotos[i]!.path;
      }
    }
    if (_newPhotos.isNotEmpty && _newPhotos[0] != null) {
      photos['photo'] = _newPhotos[0]!.path;
      photos['vehiclePhoto'] = _newPhotos[0]!.path;
    }
    final result = await ApiService.updateVehicle(vehicleId: vehicleId, fields: fields, photos: photos);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (result.success) {
      showAppSnack(context, 'Vehicle updated successfully!', isError: false);
      Navigator.pop(context, true);
    } else {
      showAppSnack(context, result.message ?? 'Update failed. Please try again.');
    }
  }

  int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  // ════════════════════════════════════════════════════════════════
  // BUILD
  // ════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: const MotorWheelLogo(textColor: Colors.white, blueColor: Color(0xFF2979FF), fontSize: 18),
          centerTitle: false,
        ),
        body: _loadingLookups
            ? _buildSkeletonLoading()
            : Form(
                key: _formKey,
                child: Theme(
                  data: Theme.of(context).copyWith(
                    canvasColor: Colors.black,
                    colorScheme: const ColorScheme.dark(primary: Color(0xFF3B82F6), surface: Colors.black, onSurface: Colors.white),
                    textTheme: const TextTheme(bodyLarge: TextStyle(color: Colors.white), bodyMedium: TextStyle(color: Colors.white)),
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
                      if (_currentStep > 0) setState(() => _currentStep -= 1);
                    },
                    controlsBuilder: (context, details) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 24.0, bottom: 24.0),
                        child: Row(children: [
                          if (_currentStep > 0) ...[
                            Expanded(
                              child: TextButton(
                                onPressed: _isSubmitting ? null : details.onStepCancel,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white24)),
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
                                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                                  : Text(_currentStep == 3 ? 'Save Changes' : 'Next', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                          ),
                        ]),
                      );
                    },
                    steps: [
                      Step(
                        title: const Text('Basic Information', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 0,
                        state: _currentStep > 0 ? StepState.complete : StepState.indexed,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _inputField(controller: _titleCtrl, label: 'Vehicle Title', hint: 'e.g. Maruti Swift VXI 2019', icon: Icons.title_rounded, required: true),
                            _searchableDropdown(label: 'Category', items: _categories, value: _selectedCategoryId, onChanged: (v) => setState(() => _selectedCategoryId = v), icon: Icons.category_rounded),
                            _inputField(controller: _yearCtrl, label: 'Year', hint: 'e.g. 2020', icon: Icons.calendar_today_rounded, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 4, required: true),
                          ]),
                        ),
                      ),
                      Step(
                        title: const Text('Specifications', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 1,
                        state: _currentStep > 1 ? StepState.complete : StepState.indexed,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _searchableDropdown(label: 'Brand', items: _brands, value: _selectedBrandId, onChanged: (v) => _onBrandChanged(v), icon: Icons.directions_car_rounded),
                            _searchableDropdown(label: 'Model', items: _models, value: _selectedModelId, onChanged: _models.isEmpty ? null : (v) => _onModelChanged(v), hint: _selectedBrandId == null ? 'Select brand first' : 'Search model...', icon: Icons.car_repair_rounded),
                            _searchableDropdown(label: 'Variant', items: _variants, value: _selectedVariantId, onChanged: _variants.isEmpty ? null : (v) => setState(() => _selectedVariantId = v), hint: _selectedModelId == null ? 'Select model first' : 'Search variant...', icon: Icons.tune_rounded),
                            _searchableDropdown(label: 'Fuel', items: _fuels, value: _selectedFuelId, onChanged: (v) => setState(() => _selectedFuelId = v), icon: Icons.local_gas_station_rounded),
                            _searchableDropdown(label: 'Transmission', items: _transmissions, value: _selectedTransmissionId, onChanged: (v) => setState(() => _selectedTransmissionId = v), icon: Icons.settings_rounded),
                            _inputField(controller: _kmDrivenCtrl, label: 'KM Driven', hint: 'e.g. 45000', icon: Icons.speed_rounded, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly]),
                            _inputField(controller: _noOfOwnersCtrl, label: 'No. of Owners', hint: 'e.g. 1', icon: Icons.person_rounded, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 2),
                          ]),
                        ),
                      ),
                      Step(
                        title: const Text('Pricing & Notes', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 2,
                        state: _currentStep > 2 ? StepState.complete : StepState.indexed,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _inputField(controller: _salesValueCtrl, label: 'Asking Price (₹)', hint: 'e.g. 350000', icon: Icons.currency_rupee_rounded, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], required: true),
                            _inputField(controller: _garageNoteCtrl, label: 'More details', hint: 'Any notes about the vehicle condition…', icon: Icons.note_alt_rounded, maxLines: 3),
                          ]),
                        ),
                      ),
                      Step(
                        title: const Text('Photos', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        isActive: _currentStep >= 3,
                        content: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: _photoSection(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ── Shimmer skeleton ──────────────────────────────────────────
  Widget _buildSkeletonLoading() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF1F222A),
      highlightColor: const Color(0xFF2E3239),
      child: ListView.builder(
        padding: const EdgeInsets.all(24),
        itemCount: 4,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: 32),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 24, height: 24, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 150, height: 20, color: Colors.white),
                const SizedBox(height: 16),
                Container(height: 60, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14))),
                const SizedBox(height: 12),
                Container(height: 60, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Photos (existing + new thumbnail + new photos grid) ───────
  Widget _photoSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_existingImages.isNotEmpty) ...[
        const Text('Current Photos', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        SizedBox(
          height: 90,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _existingImages.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CachedNetworkImage(
                imageUrl: _existingImages[i],
                width: 110, height: 90, fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Container(width: 110, height: 90, color: const Color(0xFF1F222A), child: const Icon(Icons.broken_image_rounded, color: Colors.white38)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
      GestureDetector(
        onTap: () => _showPhotoOptions(isThumbnail: true, file: _newThumbnail),
        child: _photoSlot(_newThumbnail, 'Replace Thumbnail (Cover Photo)', isLarge: true),
      ),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 5,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1),
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => _showPhotoOptions(isThumbnail: false, photoIndex: i, file: _newPhotos[i]),
          child: _photoSlot(_newPhotos[i], 'Photo ${i + 1}'),
        ),
      ),
    ]);
  }

  Widget _photoSlot(File? file, String label, {bool isLarge = false}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: isLarge ? double.infinity : null,
        height: isLarge ? 160 : null,
        decoration: BoxDecoration(
          color: const Color(0xFF1F222A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: file != null ? const Color(0xFF3B82F6) : Colors.white.withOpacity(0.15), width: file != null ? 2 : 1.5),
        ),
        child: file != null
            ? Stack(fit: StackFit.expand, children: [
                Image.file(file, fit: BoxFit.cover),
                Positioned(top: 6, right: 6, child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), shape: BoxShape.circle),
                  child: const Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                )),
              ])
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_photo_alternate_rounded, color: Colors.white54, size: isLarge ? 40 : 28),
                if (isLarge) ...[
                  const SizedBox(height: 10),
                  Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                ]
              ]),
      ),
    );
  }

  // ── Input field ─────────────────────────────────────────────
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
          fillColor: const Color(0xFF1F222A),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5)),
          focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5)),
          counterText: '',
          contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        ),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
      ),
    );
  }

  // ── Searchable dropdown (same as sell screen) ───────────────
  Widget _searchableDropdown({
    required String label,
    required List<_DropdownItem> items,
    required int? value,
    required ValueChanged<int?>? onChanged,
    required IconData icon,
    String? hint,
  }) {
    final selectedItemText = value != null
        ? items.firstWhere((e) => e.id == value, orElse: () => const _DropdownItem(0, '')).name
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: (onChanged != null) ? () => _showSearchBottomSheet(label, items, value, onChanged) : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: const BoxDecoration(color: Color(0xFF1F222A)),
            child: Row(children: [
              Icon(icon, color: Colors.white54, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    selectedItemText != null && selectedItemText.isNotEmpty ? selectedItemText : (hint ?? 'Select $label'),
                    style: TextStyle(
                      color: selectedItemText != null && selectedItemText.isNotEmpty ? Colors.white : Colors.white38,
                      fontSize: 16, fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                  ),
                ]),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 24),
            ]),
          ),
        ),
      ),
    );
  }

  void _showSearchBottomSheet(String title, List<_DropdownItem> items, int? currentValue, ValueChanged<int?> onChanged) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SearchBottomSheet(
        title: title,
        items: items,
        currentValue: currentValue,
        onSelected: (val) {
          onChanged(val);
          Navigator.pop(ctx);
        },
      ),
    );
  }
}

// ── Search Bottom Sheet (same as sell screen) ──────────────────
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
      _filteredItems = query.trim().isEmpty
          ? widget.items
          : widget.items.where((item) => item.name.toLowerCase().contains(query.toLowerCase())).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(color: Color(0xFF11141C), borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(children: [
        Center(child: Container(margin: const EdgeInsets.only(top: 12, bottom: 12), width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
        Text('Select ${widget.title}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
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
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Divider(color: Colors.white10, thickness: 1),
        Expanded(
          child: _filteredItems.isEmpty
              ? const Center(child: Text('No results found', style: TextStyle(color: Colors.white54, fontSize: 16)))
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _filteredItems.length,
                  itemBuilder: (context, index) {
                    final item = _filteredItems[index];
                    final isSelected = item.id == widget.currentValue;
                    return ListTile(
                      onTap: () => widget.onSelected(item.id),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                      title: Text(item.name, style: TextStyle(color: isSelected ? const Color(0xFF3B82F6) : Colors.white, fontSize: 16, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500)),
                      trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: Color(0xFF3B82F6)) : null,
                    );
                  },
                ),
        ),
      ]),
    );
  }
}