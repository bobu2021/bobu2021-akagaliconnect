import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/app_settings_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/rwanda_locations.dart';
import '../../utils/theme.dart';

// ── Province → Districts lookup ───────────────────────────────────────────────

const _kProvinceDistricts = <String, List<String>>{
  'Kigali City': ['Gasabo', 'Kicukiro', 'Nyarugenge'],
  'Eastern': [
    'Bugesera', 'Gatsibo', 'Kayonza', 'Kirehe',
    'Ngoma', 'Nyagatare', 'Rwamagana',
  ],
  'Northern': ['Burera', 'Gakenke', 'Gicumbi', 'Musanze', 'Rulindo'],
  'Southern': [
    'Gisagara', 'Huye', 'Kamonyi', 'Muhanga',
    'Nyamagabe', 'Nyanza', 'Nyaruguru', 'Ruhango',
  ],
  'Western': [
    'Karongi', 'Ngororero', 'Nyabihu', 'Nyamasheke',
    'Rubavu', 'Rusizi', 'Rutsiro',
  ],
};

const _kProvinceStats = <String, Map<String, int>>{
  'Kigali City': {'districts': 3, 'sectors': 35},
  'Northern':    {'districts': 5, 'sectors': 74},
  'Southern':    {'districts': 8, 'sectors': 95},
  'Eastern':     {'districts': 7, 'sectors': 94},
  'Western':     {'districts': 7, 'sectors': 118},
};

class ManageZonesScreen extends StatefulWidget {
  const ManageZonesScreen({super.key});

  @override
  State<ManageZonesScreen> createState() => _ManageZonesScreenState();
}

class _ManageZonesScreenState extends State<ManageZonesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Cascading filter state
  String? _selProvince;
  String? _selDistrict;
  String? _selSector;
  String? _selCell;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── Derived lists ─────────────────────────────────────────────────────────

  List<String> get _districts => _selProvince == null
      ? RwandaLocations.getAllDistricts()
      : (_kProvinceDistricts[_selProvince!] ?? []);

  List<String> get _sectors => _selDistrict == null
      ? []
      : RwandaLocations.getSectorsForDistrict(_selDistrict!);

  List<String> get _cells =>
      (_selDistrict == null || _selSector == null)
          ? []
          : RwandaLocations.getCellsForSector(_selDistrict!, _selSector!);

  List<String> get _villages =>
      (_selDistrict == null || _selSector == null || _selCell == null)
          ? []
          : RwandaLocations.getVillagesForCell(
              _selDistrict!, _selSector!, _selCell!);

  // ── Reset cascade from a given level downward ─────────────────────────────

  void _resetFrom(int level) {
    setState(() {
      if (level <= 0) _selProvince = null;
      if (level <= 1) _selDistrict = null;
      if (level <= 2) _selSector = null;
      if (level <= 3) _selCell = null;
    });
  }

  // ── Shared add dialog ─────────────────────────────────────────────────────

  Future<void> _showAddDialog({
    required String levelLabel,
    required String collectionPath,
    required Map<String, String> extraFields,
  }) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add $levelLabel'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: '$levelLabel name',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (confirmed == true && ctrl.text.trim().isNotEmpty) {
      await FirebaseFirestore.instance.collection(collectionPath).add({
        'name': ctrl.text.trim(),
        ...extraFields,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${ctrl.text.trim()} added successfully.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(
      String docId, String collection, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Zone'),
        content: Text('Remove "$name"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(docId)
          .delete();
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final language = Provider.of<AppSettingsService>(context, listen: true).language;
    String t(String key) => AppStrings.tr(language, key);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(t('manageZones')),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Province'),
            Tab(text: 'District'),
            Tab(text: 'Sector'),
            Tab(text: 'Cell'),
            Tab(text: 'Village'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const _ProvinceTab(),
          _DistrictTab(
            selectedProvince: _selProvince,
            districts: _districts,
            onProvinceChanged: (p) => setState(() {
              _selProvince = p;
              _resetFrom(1);
            }),
          ),
          _SectorTab(
            selectedProvince: _selProvince,
            selectedDistrict: _selDistrict,
            districts: _districts,
            sectors: _sectors,
            onProvinceChanged: (p) => setState(() {
              _selProvince = p;
              _resetFrom(1);
            }),
            onDistrictChanged: (d) => setState(() {
              _selDistrict = d;
              _resetFrom(2);
            }),
          ),
          _CellTab(
            selectedDistrict: _selDistrict,
            selectedSector: _selSector,
            districts: RwandaLocations.getAllDistricts(),
            sectors: _sectors,
            cells: _cells,
            onDistrictChanged: (d) => setState(() {
              _selDistrict = d;
              _resetFrom(2);
            }),
            onSectorChanged: (s) => setState(() {
              _selSector = s;
              _resetFrom(3);
            }),
            onAdd: () => _showAddDialog(
              levelLabel: 'Cell',
              collectionPath: 'cells',
              extraFields: {
                if (_selDistrict != null) 'district': _selDistrict!,
                if (_selSector != null) 'sector': _selSector!,
              },
            ),
            onDelete: _confirmDelete,
          ),
          _VillageTab(
            selectedDistrict: _selDistrict,
            selectedSector: _selSector,
            selectedCell: _selCell,
            sectors: _sectors,
            cells: _cells,
            villages: _villages,
            onSectorChanged: (s) => setState(() {
              _selSector = s;
              _resetFrom(3);
            }),
            onCellChanged: (c) => setState(() {
              _selCell = c;
            }),
            onAdd: () => _showAddDialog(
              levelLabel: 'Village',
              collectionPath: 'villages',
              extraFields: {
                if (_selDistrict != null) 'district': _selDistrict!,
                if (_selSector != null) 'sector': _selSector!,
                if (_selCell != null) 'cell': _selCell!,
              },
            ),
            onDelete: _confirmDelete,
          ),
        ],
      ),
    );
  }
}

// ── Tab 1: Province ───────────────────────────────────────────────────────────

class _ProvinceTab extends StatelessWidget {
  const _ProvinceTab();

  @override
  Widget build(BuildContext context) {
    final provinces = _kProvinceDistricts.keys.toList();
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: provinces.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final name = provinces[i];
        final stats = _kProvinceStats[name]!;
        return _ZoneCard(
          icon: Icons.map_rounded,
          name: name,
          subtitle:
              '${stats['districts']} districts · ${stats['sectors']} sectors',
          trailing: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'PROVINCE',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Tab 2: District ───────────────────────────────────────────────────────────

class _DistrictTab extends StatelessWidget {
  final String? selectedProvince;
  final List<String> districts;
  final ValueChanged<String?> onProvinceChanged;

  const _DistrictTab({
    required this.selectedProvince,
    required this.districts,
    required this.onProvinceChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _FilterBar(children: [
          _Dropdown(
            label: 'Province',
            value: selectedProvince,
            items: _kProvinceDistricts.keys.toList(),
            onChanged: onProvinceChanged,
            hint: 'All provinces',
          ),
        ]),
        _CountBanner('${districts.length} district${districts.length == 1 ? '' : 's'}'),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: districts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _ZoneCard(
              icon: Icons.location_city_outlined,
              name: districts[i],
              subtitle: selectedProvince ?? 'Rwanda',
            ),
          ),
        ),
      ],
    );
  }
}

// ── Tab 3: Sector ─────────────────────────────────────────────────────────────

class _SectorTab extends StatelessWidget {
  final String? selectedProvince;
  final String? selectedDistrict;
  final List<String> districts;
  final List<String> sectors;
  final ValueChanged<String?> onProvinceChanged;
  final ValueChanged<String?> onDistrictChanged;

  const _SectorTab({
    required this.selectedProvince,
    required this.selectedDistrict,
    required this.districts,
    required this.sectors,
    required this.onProvinceChanged,
    required this.onDistrictChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _FilterBar(children: [
          _Dropdown(
            label: 'Province',
            value: selectedProvince,
            items: _kProvinceDistricts.keys.toList(),
            onChanged: onProvinceChanged,
            hint: 'Pick province',
          ),
          const SizedBox(height: 10),
          _Dropdown(
            label: 'District',
            value: selectedDistrict,
            items: districts,
            onChanged: selectedProvince != null ? onDistrictChanged : null,
            hint: selectedProvince == null ? 'Pick province first' : 'Pick district',
          ),
        ]),
        if (selectedDistrict != null)
          _CountBanner('${sectors.length} sector${sectors.length == 1 ? '' : 's'} in $selectedDistrict'),
        Expanded(
          child: selectedDistrict == null
              ? const _EmptyHint('Select a province and district above')
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: sectors.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _ZoneCard(
                    icon: Icons.grid_4x4_rounded,
                    name: sectors[i],
                    subtitle: '$selectedDistrict District',
                  ),
                ),
        ),
      ],
    );
  }
}

// ── Tab 4: Cell (Firestore-backed with Add/Delete) ────────────────────────────

class _CellTab extends StatelessWidget {
  final String? selectedDistrict;
  final String? selectedSector;
  final List<String> districts;
  final List<String> sectors;
  final List<String> cells;
  final ValueChanged<String?> onDistrictChanged;
  final ValueChanged<String?> onSectorChanged;
  final VoidCallback onAdd;
  final Future<void> Function(String docId, String collection, String name)
      onDelete;

  const _CellTab({
    required this.selectedDistrict,
    required this.selectedSector,
    required this.districts,
    required this.sectors,
    required this.cells,
    required this.onDistrictChanged,
    required this.onSectorChanged,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // Determine the stream: Firestore cells filtered by district+sector
    Stream<QuerySnapshot>? stream;
    if (selectedDistrict != null && selectedSector != null) {
      stream = FirebaseFirestore.instance
          .collection('cells')
          .where('district', isEqualTo: selectedDistrict)
          .where('sector', isEqualTo: selectedSector)
          .snapshots();
    }

    return Column(
      children: [
        _FilterBar(children: [
          _Dropdown(
            label: 'District',
            value: selectedDistrict,
            items: districts,
            onChanged: onDistrictChanged,
            hint: 'Pick district',
          ),
          const SizedBox(height: 10),
          _Dropdown(
            label: 'Sector',
            value: selectedSector,
            items: sectors,
            onChanged: selectedDistrict != null ? onSectorChanged : null,
            hint: selectedDistrict == null ? 'Pick district first' : 'Pick sector',
          ),
        ]),
        Expanded(
          child: selectedSector == null
              ? const _EmptyHint('Select district and sector above')
              : Column(
                  children: [
                    // Static cells from RwandaLocations
                    if (cells.isNotEmpty) ...[
                      _CountBanner(
                          '${cells.length} cell${cells.length == 1 ? '' : 's'} in $selectedSector (official)'),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                          itemCount: cells.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) => _ZoneCard(
                            icon: Icons.grid_view_outlined,
                            name: cells[i],
                            subtitle:
                                '$selectedSector · $selectedDistrict',
                          ),
                        ),
                      ),
                    ] else ...[
                      // Firestore custom cells
                      StreamBuilder<QuerySnapshot>(
                        stream: stream,
                        builder: (context, snap) {
                          final docs = snap.data?.docs ?? [];
                          if (snap.connectionState ==
                              ConnectionState.waiting) {
                            return const Expanded(
                              child: Center(
                                  child: CircularProgressIndicator()),
                            );
                          }
                          if (docs.isEmpty) {
                            return const Expanded(
                              child: _EmptyHint(
                                  'No cells found. Tap + to add one.'),
                            );
                          }
                          return Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                  16, 8, 16, 80),
                              itemCount: docs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final data = docs[i].data()
                                    as Map<String, dynamic>;
                                return _ZoneCard(
                                  icon: Icons.grid_view_outlined,
                                  name: data['name'] ?? '',
                                  subtitle:
                                      '${data['sector'] ?? ''} · ${data['district'] ?? ''}',
                                  onDelete: () => onDelete(
                                    docs[i].id,
                                    'cells',
                                    data['name'] ?? '',
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

// ── Tab 5: Village (Firestore-backed with Add/Delete) ─────────────────────────

class _VillageTab extends StatelessWidget {
  final String? selectedSector;
  final String? selectedCell;
  final String? selectedDistrict;
  final List<String> sectors;
  final List<String> cells;
  final List<String> villages;
  final ValueChanged<String?> onSectorChanged;
  final ValueChanged<String?> onCellChanged;
  final VoidCallback onAdd;
  final Future<void> Function(String docId, String collection, String name)
      onDelete;

  const _VillageTab({
    required this.selectedSector,
    required this.selectedCell,
    required this.selectedDistrict,
    required this.sectors,
    required this.cells,
    required this.villages,
    required this.onSectorChanged,
    required this.onCellChanged,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    Stream<QuerySnapshot>? stream;
    if (selectedCell != null) {
      stream = FirebaseFirestore.instance
          .collection('villages')
          .where('cell', isEqualTo: selectedCell)
          .snapshots();
    }

    return Column(
      children: [
        _FilterBar(children: [
          _Dropdown(
            label: 'Sector',
            value: selectedSector,
            items: sectors,
            onChanged: onSectorChanged,
            hint: sectors.isEmpty ? 'Pick district first' : 'Pick sector',
          ),
          const SizedBox(height: 10),
          _Dropdown(
            label: 'Cell',
            value: selectedCell,
            items: cells,
            onChanged: selectedSector != null ? onCellChanged : null,
            hint: selectedSector == null ? 'Pick sector first' : 'Pick cell',
          ),
        ]),
        Expanded(
          child: selectedCell == null
              ? const _EmptyHint('Select sector and cell above')
              : Column(
                  children: [
                    // Static villages from RwandaLocations
                    if (villages.isNotEmpty) ...[
                      _CountBanner(
                          '${villages.length} village${villages.length == 1 ? '' : 's'} in $selectedCell'),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                          itemCount: villages.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) => _ZoneCard(
                            icon: Icons.place_outlined,
                            name: villages[i],
                            subtitle:
                                '$selectedCell · $selectedSector',
                          ),
                        ),
                      ),
                    ] else ...[
                      // Firestore custom villages
                      StreamBuilder<QuerySnapshot>(
                        stream: stream,
                        builder: (context, snap) {
                          if (snap.connectionState ==
                              ConnectionState.waiting) {
                            return const Expanded(
                              child: Center(
                                  child: CircularProgressIndicator()),
                            );
                          }
                          final docs = snap.data?.docs ?? [];
                          if (docs.isEmpty) {
                            return const Expanded(
                              child: _EmptyHint(
                                  'No villages found. Tap + to add one.'),
                            );
                          }
                          return Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                  16, 8, 16, 80),
                              itemCount: docs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final data = docs[i].data()
                                    as Map<String, dynamic>;
                                return _ZoneCard(
                                  icon: Icons.place_outlined,
                                  name: data['name'] ?? '',
                                  subtitle:
                                      '${data['cell'] ?? ''} · ${data['sector'] ?? ''}',
                                  onDelete: () => onDelete(
                                    docs[i].id,
                                    'villages',
                                    data['name'] ?? '',
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

// ── Shared small widgets ──────────────────────────────────────────────────────

class _FilterBar extends StatelessWidget {
  final List<Widget> children;
  const _FilterBar({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      );
}

class _Dropdown extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> items;
  final ValueChanged<String?>? onChanged;
  final String hint;

  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        key: ValueKey(value),
        initialValue: value,
        isExpanded: true,
        items: items
            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
            .toList(),
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border:
              OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          hintText: hint,
        ),
      );
}

class _CountBanner extends StatelessWidget {
  final String text;
  const _CountBanner(this.text);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: AppColors.primary.withValues(alpha: 0.04),
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          text,
          style: const TextStyle(
              fontSize: 12, color: AppColors.textSecondary),
        ),
      );
}

class _EmptyHint extends StatelessWidget {
  final String message;
  const _EmptyHint(this.message);

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.map_outlined,
                size: 52, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}

class _ZoneCard extends StatelessWidget {
  final IconData icon;
  final String name;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onDelete;

  const _ZoneCard({
    required this.icon,
    required this.name,
    required this.subtitle,
    this.trailing,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primary, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    color: AppColors.error, size: 20),
                onPressed: onDelete,
                tooltip: 'Delete',
              ),
          ],
        ),
      );
}
