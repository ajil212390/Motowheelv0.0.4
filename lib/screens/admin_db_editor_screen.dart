import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../screens/splash_screen.dart' show kBgImageAsset;
import '../widgets/app_alerts.dart';

class _DropdownItem {
  final int id;
  final String name;
  const _DropdownItem(this.id, this.name);
}

class AdminDbEditorScreen extends StatefulWidget {
  const AdminDbEditorScreen({super.key});

  @override
  State<AdminDbEditorScreen> createState() => _AdminDbEditorScreenState();
}

enum _DbType { categories, brands, models, variants }

class _AdminDbEditorScreenState extends State<AdminDbEditorScreen> {
  _DbType _currentType = _DbType.categories;

  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _filteredItems = [];
  
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _addCtrl = TextEditingController();
  bool _isAdding = false;

  // For models and variants
  List<_DropdownItem> _brands = [];
  List<_DropdownItem> _models = [];
  int? _selectedBrandId;
  int? _selectedModelId;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(_filter);
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _addCtrl.dispose();
    super.dispose();
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filteredItems = List.from(_items);
      } else {
        _filteredItems = _items.where((e) => _name(e).toLowerCase().contains(q)).toList();
      }
    });
  }

  Future<void> _loadData() async {
    setState(() { _loading = true; _error = null; });
    
    if (_currentType == _DbType.categories) {
      final res = await ApiService.getCategoriesAll();
      _handleRes(res);
    } else if (_currentType == _DbType.brands) {
      final res = await ApiService.getBrandsAll();
      _handleRes(res);
    } else if (_currentType == _DbType.models) {
      await _loadBrandsLookup();
      if (_selectedBrandId != null) {
        final res = await ApiService.getModels(_selectedBrandId!);
        _handleRes(res);
      } else {
        setState(() { _items = []; _filteredItems = []; _loading = false; });
      }
    } else if (_currentType == _DbType.variants) {
      await _loadBrandsLookup();
      if (_selectedBrandId != null) {
        await _loadModelsLookup(_selectedBrandId!);
        if (_selectedModelId != null) {
          final res = await ApiService.getVariants(_selectedModelId!);
          _handleRes(res);
        } else {
          setState(() { _items = []; _filteredItems = []; _loading = false; });
        }
      } else {
        setState(() { _items = []; _filteredItems = []; _loading = false; });
      }
    }
  }

  void _handleRes(ApiListResult res) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.success) {
        _items = res.data ?? [];
        _filteredItems = List.from(_items);
        _error = null;
      } else if ((_currentType == _DbType.models || _currentType == _DbType.variants) &&
          (res.message?.contains('404') ?? false)) {
        _items = [];
        _filteredItems = [];
        _error = null;
      } else {
        _error = res.message;
      }
    });
  }

  Future<void> _loadBrandsLookup() async {
    final res = await ApiService.getBrandsAll();
    if (!mounted) return;
    if (res.success) {
      setState(() {
        _brands = (res.data ?? []).map((e) => _DropdownItem(_id(e), _name(e))).toList();
        if (_brands.isNotEmpty && _selectedBrandId == null) {
          _selectedBrandId = _brands.first.id;
        }
      });
    }
  }

  Future<void> _loadModelsLookup(int brandId) async {
    final res = await ApiService.getModels(brandId);
    if (!mounted) return;
    if (res.success) {
      setState(() {
        _models = (res.data ?? []).map((e) => _DropdownItem(_id(e), _name(e))).toList();
        if (_models.isNotEmpty) {
          // If the previously selected model isn't in this brand's list, pick the first one
          if (!_models.any((m) => m.id == _selectedModelId)) {
            _selectedModelId = _models.first.id;
          }
        } else {
          _selectedModelId = null;
        }
      });
    }
  }

  int _id(Map<String, dynamic> item) {
    final v = item['vehicleCategoryId'] ?? item['vehicleBrandId'] ?? item['vehicleModelId'] ?? item['vehicleVariantId'] ?? item['id'] ?? 0;
    return v is int ? v : int.tryParse(v.toString()) ?? 0;
  }

  String _name(Map<String, dynamic> item) =>
      item['vehicleCategoryName']?.toString() ?? 
      item['vehicleBrandName']?.toString() ?? 
      item['vehicleModelName']?.toString() ?? 
      item['vehicleVariantName']?.toString() ?? 
      item['name']?.toString() ?? '';

  Future<void> _add() async {
    final name = _addCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _isAdding = true);
    
    ApiResult res;
    if (_currentType == _DbType.categories) {
      res = await ApiService.createCategory(name);
    } else if (_currentType == _DbType.brands) {
      res = await ApiService.createBrand(name);
    } else if (_currentType == _DbType.models) {
      if (_selectedBrandId == null) {
        _snack('Please select a brand first', isError: true);
        setState(() => _isAdding = false);
        return;
      }
      res = await ApiService.createModel(_selectedBrandId!, name);
    } else {
      if (_selectedModelId == null) {
        _snack('Please select a model first', isError: true);
        setState(() => _isAdding = false);
        return;
      }
      res = await ApiService.createVariant(_selectedModelId!, name);
    }

    if (!mounted) return;
    setState(() => _isAdding = false);
    if (res.success) {
      _addCtrl.clear();
      _snack('Added successfully!');
      _loadData();
    } else {
      _snack(res.message ?? 'Failed to add', isError: true);
    }
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final ctrl = TextEditingController(text: _name(item));
    final confirmed = await _inputDialog('Edit', 'Name', ctrl);
    if (!confirmed || ctrl.text.trim().isEmpty) return;
    
    final id = _id(item);
    final newName = ctrl.text.trim();
    ApiResult res;

    if (_currentType == _DbType.categories) {
      res = await ApiService.updateCategory(id, newName);
    } else if (_currentType == _DbType.brands) {
      res = await ApiService.updateBrand(id, newName);
    } else if (_currentType == _DbType.models) {
      res = await ApiService.updateModel(id, _selectedBrandId!, newName);
    } else {
      res = await ApiService.updateVariant(id, _selectedModelId!, newName);
    }

    if (!mounted) return;
    if (res.success) { _snack('Updated!'); _loadData(); } else { _snack(res.message ?? 'Failed', isError: true); }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final ok = await _confirm('Delete "${_name(item)}"?');
    if (!ok) return;
    
    final id = _id(item);
    ApiResult res;

    if (_currentType == _DbType.categories) {
      res = await ApiService.deleteCategory(id);
    } else if (_currentType == _DbType.brands) {
      res = await ApiService.deleteBrand(id);
    } else if (_currentType == _DbType.models) {
      res = await ApiService.deleteModel(id);
    } else {
      res = await ApiService.deleteVariant(id);
    }

    if (!mounted) return;
    if (res.success) { _snack('Deleted!'); _loadData(); } else { _snack(res.message ?? 'Failed', isError: true); }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
                  // ── Header ────────────────────────────────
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Database Editor',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                'Manage Master Records',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Type Selector ────────────────────────────────
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _typeChip(_DbType.categories, 'Categories', Icons.category_rounded),
                        const SizedBox(width: 10),
                        _typeChip(_DbType.brands, 'Brands', Icons.directions_car_rounded),
                        const SizedBox(width: 10),
                        _typeChip(_DbType.models, 'Models', Icons.car_repair_rounded),
                        const SizedBox(width: 10),
                        _typeChip(_DbType.variants, 'Variants', Icons.tune_rounded),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── Lookups for Models & Variants ────────────────
                  if (_currentType == _DbType.models || _currentType == _DbType.variants)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _searchableDropdown(
                        label: 'Brand',
                        items: _brands,
                        value: _selectedBrandId,
                        icon: Icons.directions_car_rounded,
                        onChanged: (v) {
                          setState(() { 
                            _selectedBrandId = v; 
                            _selectedModelId = null;
                            _items = [];
                            _filteredItems = [];
                          });
                          _loadData();
                        },
                      ),
                    ),
                  if (_currentType == _DbType.variants)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _searchableDropdown(
                        label: 'Model',
                        items: _models,
                        value: _selectedModelId,
                        icon: Icons.car_repair_rounded,
                        hint: _selectedBrandId == null ? 'Select brand first' : 'Select Model',
                        onChanged: _models.isEmpty ? null : (v) {
                          setState(() { 
                            _selectedModelId = v; 
                            _items = [];
                            _filteredItems = [];
                          });
                          _loadData();
                        },
                      ),
                    ),

                  // ── Search & Add ────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            style: const TextStyle(color: Colors.white, fontSize: 16),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.black,
                              hintText: 'Search...',
                              hintStyle: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 16),
                              prefixIcon: Icon(Icons.search_rounded, color: Colors.white.withOpacity(0.75), size: 22),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(color: Colors.white.withOpacity(0.75), width: 1.5),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(color: Colors.white.withOpacity(0.9), width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: () => _showAddDialog(),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3B82F6).withOpacity(0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(Icons.add_rounded, color: Colors.white, size: 20),
                                SizedBox(width: 6),
                                Text(
                                  'Add New',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── List ────────────────────────────────
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6))))
                        : _error != null
                            ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                            : _filteredItems.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.layers_clear_rounded, color: Colors.white.withOpacity(0.2), size: 48),
                                        const SizedBox(height: 12),
                                        Text('No items found', style: TextStyle(color: Colors.white.withOpacity(0.5))),
                                      ],
                                    ),
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: _filteredItems.length,
                                    itemBuilder: (context, index) {
                                      final item = _filteredItems[index];
                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 12),
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.05),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: Colors.white.withOpacity(0.1)),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _name(item),
                                                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                                              ),
                                            ),
                                            GestureDetector(
                                              onTap: () => _edit(item),
                                              child: Container(
                                                padding: const EdgeInsets.all(8),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF3B82F6).withOpacity(0.15),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: const Icon(Icons.edit_rounded, color: Color(0xFF3B82F6), size: 16),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            GestureDetector(
                                              onTap: () => _delete(item),
                                              child: Container(
                                                padding: const EdgeInsets.all(8),
                                                decoration: BoxDecoration(
                                                  color: Colors.red.withOpacity(0.15),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 16),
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

  Widget _typeChip(_DbType type, String label, IconData icon) {
    final isSelected = _currentType == type;
    return GestureDetector(
      onTap: () {
        if (_currentType != type) {
          setState(() {
            _currentType = type;
            _searchCtrl.clear();
          });
          _loadData();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3B82F6) : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF3B82F6) : Colors.white.withOpacity(0.1),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? Colors.white : Colors.white54, size: 16),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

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
        onTap: (onChanged != null) 
            ? () => _showSearchBottomSheet(label, items, value, onChanged)
            : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                Icon(icon, color: Colors.white54, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        selectedItemText != null && selectedItemText.isNotEmpty 
                            ? selectedItemText 
                            : (hint ?? 'Select $label'),
                        style: TextStyle(
                          color: selectedItemText != null && selectedItemText.isNotEmpty 
                              ? Colors.white 
                              : Colors.white38,
                          fontSize: 15,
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

  void _showSearchBottomSheet(String title, List<_DropdownItem> items, int? currentValue, ValueChanged<int?> onChanged) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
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

  Future<void> _showAddDialog() async {
    _addCtrl.clear();
    final confirmed = await _inputDialog('Add New', 'Name', _addCtrl);
    if (confirmed && _addCtrl.text.trim().isNotEmpty) {
      _add();
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    showAppSnack(context, msg, isError: isError, duration: const Duration(seconds: 3));
  }

  Future<bool> _confirm(String msg) async =>
      await showDialog<bool>(context: context, builder: (ctx) => _ConfirmDialog(message: msg)) ?? false;

  Future<bool> _inputDialog(String title, String label, TextEditingController ctrl) async =>
      await showDialog<bool>(context: context, builder: (ctx) => _InputDialog(title: title, label: label, controller: ctrl)) ?? false;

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
}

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
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Color(0xFF11141C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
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
          Text('Select ${widget.title}', 
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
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
                        title: Text(
                          item.name,
                          style: TextStyle(
                            color: isSelected ? const Color(0xFF3B82F6) : Colors.white,
                            fontSize: 16,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                        trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: Color(0xFF3B82F6)) : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmDialog extends StatelessWidget {
  final String message;
  const _ConfirmDialog({required this.message});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      title: const Text(
        'Confirm',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 28,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 16,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel', style: TextStyle(color: Colors.white70, fontSize: 16)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete', style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold, fontSize: 16)),
        ),
      ],
    );
  }
}

class _InputDialog extends StatelessWidget {
  final String title;
  final String label;
  final TextEditingController controller;

  const _InputDialog({required this.title, required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 32,
        ),
      ),
      content: Container(
        width: double.maxFinite,
        height: 58,
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3B82F6), width: 2),
        ),
        child: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white, fontSize: 18),
          decoration: InputDecoration(
            hintText: label,
            hintStyle: const TextStyle(color: Colors.white38, fontSize: 18),
            filled: true,
            fillColor: Colors.black,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          autofocus: true,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel', style: TextStyle(color: Colors.white70, fontSize: 16)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Save', style: TextStyle(color: Color(0xFF3B82F6), fontWeight: FontWeight.bold, fontSize: 16)),
        ),
      ],
    );
  }
}
