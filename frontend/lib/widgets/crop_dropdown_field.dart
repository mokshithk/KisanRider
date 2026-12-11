import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../l10n/app_strings.dart';
import '../services/api_service.dart';

const Color _kFarmerGreen = Color(0xFF2E7D32);

/// Fetches, deduplicates, and caches unique Karnataka crop names for dropdowns.
class CropOptionsRepository {
  CropOptionsRepository._();

  static const List<String> fallbackKarnatakaCrops = [
    'Arecanut',
    'Banana',
    'Beans',
    'Cardamom',
    'Carrot',
    'Cashew',
    'Cocoa',
    'Coconut',
    'Coffee',
    'Cotton',
    'Ginger',
    'Grapes',
    'Jowar',
    'Maize',
    'Onion',
    'Paddy',
    'Pepper',
    'Potato',
    'Ragi',
    'Soybean',
    'Sugarcane',
    'Sunflower',
    'Tomato',
    'Tur dal',
  ];

  static List<String>? _cachedCrops;

  static void clearCache() {
    _cachedCrops = null;
  }

  /// Deduplicate crop names (case-insensitive) and sort alphabetically.
  static List<String> dedupeAndSortCrops(Iterable<dynamic> rawCrops) {
    final seen = <String, String>{};
    for (final item in rawCrops) {
      final clean = (item ?? '').toString().trim();
      if (clean.isEmpty) continue;
      seen.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    final list = seen.values.toList(growable: false);
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Fetch unique Karnataka crops from `/mandi-crops/` (or `/mandi-rates/`),
  /// falling back to [fallbackKarnatakaCrops] if the network request fails.
  static Future<List<String>> fetchKarnatakaCrops({
    http.Client? client,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedCrops != null && _cachedCrops!.isNotEmpty) {
      return _cachedCrops!;
    }

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;

    try {
      final cropsUri = Uri.parse('${ApiService.baseUrl}/mandi-crops/');
      final cropsResp = await httpClient
          .get(cropsUri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      if (cropsResp.statusCode == 200) {
        final decoded = jsonDecode(cropsResp.body);
        if (decoded is Map<String, dynamic> && decoded['crops'] is List) {
          final parsed = dedupeAndSortCrops(decoded['crops'] as List<dynamic>);
          if (parsed.isNotEmpty) {
            _cachedCrops = parsed;
            return parsed;
          }
        }
      }

      // Fallback to All-Karnataka `/mandi-rates/` (e.g. if backend hasn't added
      // `/mandi-crops/` yet) and deduplicate the crop names client-side.
      final ratesUri = Uri.parse('${ApiService.baseUrl}/mandi-rates/');
      final ratesResp = await httpClient
          .get(ratesUri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      if (ratesResp.statusCode == 200) {
        final decoded = jsonDecode(ratesResp.body);
        if (decoded is Map<String, dynamic> && decoded['rates'] is List) {
          final rawNames = (decoded['rates'] as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map((r) => r['crop']);
          final parsed = dedupeAndSortCrops(rawNames);
          if (parsed.isNotEmpty) {
            _cachedCrops = parsed;
            return parsed;
          }
        }
      }
    } catch (_) {
      // Fall through to local Karnataka dummy crops below.
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }

    _cachedCrops = fallbackKarnatakaCrops;
    return fallbackKarnatakaCrops;
  }
}

/// Read-only crop selector backed by a searchable Karnataka APMC crop sheet.
class CropDropdownField extends StatefulWidget {
  const CropDropdownField({
    super.key,
    required this.controller,
    this.decoration,
    this.validator,
    this.enabled = true,
    this.hintText,
    this.cropLoader,
    this.onChanged,
  });

  final TextEditingController controller;
  final InputDecoration? decoration;
  final String? Function(String?)? validator;
  final bool enabled;
  final String? hintText;
  final Future<List<String>> Function({bool forceRefresh})? cropLoader;
  final ValueChanged<String>? onChanged;

  @override
  State<CropDropdownField> createState() => _CropDropdownFieldState();
}

class _CropDropdownFieldState extends State<CropDropdownField> {
  List<String>? _crops;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCrops());
  }

  Future<List<String>> _loadCrops({bool forceRefresh = false}) async {
    if (!forceRefresh && _crops != null && _crops!.isNotEmpty) {
      return _crops!;
    }
    if (mounted) setState(() => _isLoading = true);
    try {
      final raw = widget.cropLoader != null
          ? await widget.cropLoader!(forceRefresh: forceRefresh)
          : await CropOptionsRepository.fetchKarnatakaCrops(
              forceRefresh: forceRefresh,
            );
      final normalized = CropOptionsRepository.dedupeAndSortCrops(raw);
      final resolved = normalized.isNotEmpty
          ? normalized
          : CropOptionsRepository.fallbackKarnatakaCrops;
      if (mounted) {
        setState(() {
          _crops = resolved;
          _isLoading = false;
        });
      }
      return resolved;
    } catch (_) {
      const fallback = CropOptionsRepository.fallbackKarnatakaCrops;
      if (mounted) {
        setState(() {
          _crops = fallback;
          _isLoading = false;
        });
      }
      return fallback;
    }
  }

  Future<void> _openCropPicker() async {
    if (!widget.enabled) return;

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _CropSearchSheet(
        initialCrops: _crops,
        selectedCrop: widget.controller.text.trim(),
        loadCrops: _loadCrops,
      ),
    );

    if (!mounted || selected == null) return;
    widget.controller.text = selected;
    widget.onChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final baseDecoration = widget.decoration ??
        InputDecoration(
          labelText: context.tr('Crop Name'),
          hintText: widget.hintText ?? context.tr('Select crop'),
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.eco_outlined),
        );

    final effectiveDecoration = baseDecoration.copyWith(
      hintText: baseDecoration.hintText ?? widget.hintText ?? context.tr('Select crop'),
      suffixIcon: baseDecoration.suffixIcon ??
          (_isLoading && _crops == null
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _kFarmerGreen,
                    ),
                  ),
                )
              : const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _kFarmerGreen,
                )),
    );

    return TextFormField(
      controller: widget.controller,
      readOnly: true,
      enabled: widget.enabled,
      onTap: widget.enabled ? _openCropPicker : null,
      decoration: effectiveDecoration,
      validator: widget.validator,
    );
  }
}

class _CropSearchSheet extends StatefulWidget {
  const _CropSearchSheet({
    required this.initialCrops,
    required this.selectedCrop,
    required this.loadCrops,
  });

  final List<String>? initialCrops;
  final String selectedCrop;
  final Future<List<String>> Function({bool forceRefresh}) loadCrops;

  @override
  State<_CropSearchSheet> createState() => _CropSearchSheetState();
}

class _CropSearchSheetState extends State<_CropSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  late List<String> _crops;
  bool _loading = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _crops = widget.initialCrops ?? const [];
    if (_crops.isEmpty) {
      unawaited(_refresh(force: false));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool force = true}) async {
    setState(() => _loading = true);
    final loaded = await widget.loadCrops(forceRefresh: force);
    if (!mounted) return;
    setState(() {
      _crops = loaded;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final trimmedQuery = _query.trim().toLowerCase();
    final filtered = trimmedQuery.isEmpty
        ? _crops
        : _crops
            .where((crop) => crop.toLowerCase().contains(trimmedQuery))
            .toList(growable: false);

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72 + bottomInset,
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.eco_outlined, color: _kFarmerGreen, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('Select Crop'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Refresh'),
                    onPressed: _loading ? null : () => _refresh(force: true),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val),
                decoration: InputDecoration(
                  hintText: context.tr('Search crops...'),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.clear, size: 18),
                        )
                      : null,
                  filled: true,
                  fillColor: const Color(0xFFF6F7F6),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading && _crops.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(color: _kFarmerGreen),
                          const SizedBox(height: 12),
                          Text(
                            context.tr('Loading crops…'),
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    )
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            context.tr('No matching crops found'),
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: Colors.grey.shade200,
                          ),
                          itemBuilder: (ctx, index) {
                            final crop = filtered[index];
                            final isSelected = crop.toLowerCase() ==
                                widget.selectedCrop.toLowerCase();
                            return ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              tileColor:
                                  isSelected ? const Color(0xFFF4FAF4) : null,
                              title: Text(
                                crop,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? _kFarmerGreen
                                      : const Color(0xFF1E2420),
                                ),
                              ),
                              trailing: isSelected
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: _kFarmerGreen,
                                      size: 20,
                                    )
                                  : null,
                              onTap: () => Navigator.of(context).pop(crop),
                            );
                          },
                        ),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
