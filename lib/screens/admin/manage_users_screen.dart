import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/app_settings_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/theme.dart';

// ── Province → Districts lookup (same as manage_zones_screen) ─────────────────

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

const _kDistrictToProvince = <String, String>{
  'Gasabo': 'Kigali City', 'Kicukiro': 'Kigali City', 'Nyarugenge': 'Kigali City',
  'Bugesera': 'Eastern', 'Gatsibo': 'Eastern', 'Kayonza': 'Eastern',
  'Kirehe': 'Eastern', 'Ngoma': 'Eastern', 'Nyagatare': 'Eastern', 'Rwamagana': 'Eastern',
  'Burera': 'Northern', 'Gakenke': 'Northern', 'Gicumbi': 'Northern',
  'Musanze': 'Northern', 'Rulindo': 'Northern',
  'Gisagara': 'Southern', 'Huye': 'Southern', 'Kamonyi': 'Southern',
  'Muhanga': 'Southern', 'Nyamagabe': 'Southern', 'Nyanza': 'Southern',
  'Nyaruguru': 'Southern', 'Ruhango': 'Southern',
  'Karongi': 'Western', 'Ngororero': 'Western', 'Nyabihu': 'Western',
  'Nyamasheke': 'Western', 'Rubavu': 'Western', 'Rusizi': 'Western', 'Rutsiro': 'Western',
};

// ── Role meta ─────────────────────────────────────────────────────────────────

const _kRoleFilters = [
  'All', 'Cell Leader', 'Village Leader', 'Citizen', 'Admin',
];

String _roleKey(String label) {
  switch (label) {
    case 'Cell Leader':    return 'cell_leader';
    case 'Village Leader': return 'village_leader';
    case 'Citizen':        return 'citizen';
    case 'Admin':          return 'admin';
    default:               return '';
  }
}

Color _roleColor(String role) {
  switch (role) {
    case 'admin':          return const Color(0xFF1B5E20);
    case 'cell_leader':    return const Color(0xFF1565C0);
    case 'village_leader': return const Color(0xFF6A1B9A);
    case 'citizen':        return const Color(0xFFE65100);
    default:               return AppColors.textMuted;
  }
}

String _roleLabel(String role) {
  switch (role) {
    case 'admin':          return 'Admin';
    case 'cell_leader':    return 'Cell Leader';
    case 'village_leader': return 'Village Leader';
    case 'citizen':        return 'Citizen';
    default:               return role;
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _roleFilter = 'All';
  String? _provinceFilter;
  String? _districtFilter;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(
      () => setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase()),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> get _districtsForProvince =>
      _provinceFilter == null ? [] : (_kProvinceDistricts[_provinceFilter!] ?? []);

  // ── Apply all filters ─────────────────────────────────────────────────────

  List<QueryDocumentSnapshot> _applyFilters(
      List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;

      // ── Text search (name / phone / username) ───────────────────────────
      if (_searchQuery.isNotEmpty) {
        final name =
            (data['fullName'] as String? ?? '').toLowerCase();
        final username =
            (data['username'] as String? ?? '').toLowerCase();
        final phone = (data['phone'] as String? ?? '');
        if (!name.contains(_searchQuery) &&
            !username.contains(_searchQuery) &&
            !phone.contains(_searchQuery)) {
          return false;
        }
      }

      // ── Role filter ─────────────────────────────────────────────────────
      if (_roleFilter != 'All') {
        final role = (data['role'] as String?) ?? '';
        if (role != _roleKey(_roleFilter)) return false;
      }

      // ── Province filter ─────────────────────────────────────────────────
      if (_provinceFilter != null) {
        final district = (data['district'] as String?) ?? '';
        if (_kDistrictToProvince[district] != _provinceFilter) return false;
      }

      // ── District filter ─────────────────────────────────────────────────
      if (_districtFilter != null) {
        final district = (data['district'] as String?) ?? '';
        if (district != _districtFilter) return false;
      }

      return true;
    }).toList();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final language = Provider.of<AppSettingsService>(context, listen: true).language;
    String t(String key) => AppStrings.tr(language, key);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(t('manageUsers'))),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          final allDocs = snapshot.data?.docs ?? [];
          final docs = _applyFilters(allDocs);

          return Column(
            children: [
              // ── Search bar ───────────────────────────────────────────────
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search by name, phone or username…',
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: AppColors.textMuted, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded,
                                size: 18, color: AppColors.textMuted),
                            onPressed: () => _searchCtrl.clear(),
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                          color: AppColors.primary, width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                  ),
                ),
              ),

              // ── Role filter chips ─────────────────────────────────────────
              Container(
                color: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _kRoleFilters.map((role) {
                      final selected = _roleFilter == role;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(role),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _roleFilter = role),
                          selectedColor:
                              AppColors.primary.withValues(alpha: 0.15),
                          checkmarkColor: AppColors.primary,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: selected
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: selected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // ── Location filter (Province → District) ─────────────────────
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_provinceFilter),
                        initialValue: _provinceFilter,
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                              value: null, child: Text('All provinces')),
                          ..._kProvinceDistricts.keys.map(
                            (p) => DropdownMenuItem(value: p, child: Text(p)),
                          ),
                        ],
                        onChanged: (p) => setState(() {
                          _provinceFilter = p;
                          _districtFilter = null;
                        }),
                        decoration: InputDecoration(
                          labelText: 'Province',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_districtFilter),
                        initialValue: _districtFilter,
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                              value: null, child: Text('All districts')),
                          ..._districtsForProvince.map(
                            (d) => DropdownMenuItem(value: d, child: Text(d)),
                          ),
                        ],
                        onChanged: _provinceFilter != null
                            ? (d) => setState(() => _districtFilter = d)
                            : null,
                        decoration: InputDecoration(
                          labelText: 'District',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                          hintText: _provinceFilter == null
                              ? 'Pick province first'
                              : 'All districts',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // ── Result count ──────────────────────────────────────────────
              Container(
                width: double.infinity,
                color: AppColors.primary.withValues(alpha: 0.04),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  snapshot.connectionState == ConnectionState.waiting
                      ? 'Loading…'
                      : '${docs.length} user${docs.length == 1 ? '' : 's'} found  (${allDocs.length} total)',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ),

              // ── User list ─────────────────────────────────────────────────
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : docs.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.people_outline_rounded,
                                    size: 56, color: AppColors.textMuted),
                                SizedBox(height: 12),
                                Text('No users match your filters',
                                    style: TextStyle(
                                        fontSize: 15,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w500)),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: docs.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final data = docs[i].data()
                                  as Map<String, dynamic>;
                              return _UserCard(data: data);
                            },
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── User card ─────────────────────────────────────────────────────────────────

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _UserCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final role = (data['role'] as String?) ?? 'citizen';
    final name = (data['fullName'] as String?) ?? 'Unknown';
    final phone = (data['phone'] as String?) ?? '—';
    final district = (data['district'] as String?) ?? '';
    final sector = (data['sector'] as String?) ?? '';
    final cell = (data['cell'] as String?) ?? '';
    final village = (data['village'] as String?) ?? '';
    final registeredBy = (data['registeredBy'] as String?);
    final color = _roleColor(role);

    // Build a readable location string from most-specific to least
    final locationParts = <String>[
      if (village.isNotEmpty) village,
      if (cell.isNotEmpty) cell,
      if (sector.isNotEmpty) sector,
      if (district.isNotEmpty) district,
    ];
    final location = locationParts.isEmpty ? '—' : locationParts.join(', ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Avatar ──────────────────────────────────────────────────────
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // ── Details ──────────────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name + role badge
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _roleLabel(role),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),

                // Phone
                Row(
                  children: [
                    const Icon(Icons.phone_outlined,
                        size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 5),
                    Text(
                      phone,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Location
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        location,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),

                // Registered-by chain of trust (if present)
                if (registeredBy != null && registeredBy.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.verified_user_outlined,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Registered by: $registeredBy',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                            fontStyle: FontStyle.italic,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
