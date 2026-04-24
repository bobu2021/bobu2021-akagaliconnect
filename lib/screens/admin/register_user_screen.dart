import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/auth_service.dart';
import '../../utils/rwanda_locations.dart';
import '../../utils/theme.dart';

class RegisterUserScreen extends StatefulWidget {
  /// When true, role is locked to [lockedRole] and the role dropdown is hidden.
  final bool lockRole;
  final String lockedRole;

  /// Pre-fill location fields (e.g. when a leader registers a citizen in their area).
  /// When all four are provided the location section is locked (read-only).
  final String? prefillDistrict;
  final String? prefillSector;
  final String? prefillCell;
  final String? prefillVillage;

  const RegisterUserScreen({
    super.key,
    this.lockRole = false,
    this.lockedRole = 'citizen',
    this.prefillDistrict,
    this.prefillSector,
    this.prefillCell,
    this.prefillVillage,
  });

  @override
  State<RegisterUserScreen> createState() => _RegisterUserScreenState();
}

class _RegisterUserScreenState extends State<RegisterUserScreen> {
  final _formKey = GlobalKey<FormState>();

  // Personal info controllers
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _nationalIdCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  // Role
  late String _selectedRole;

  // Location state (cascading dropdowns)
  String? _selectedDistrict;
  String? _selectedSector;
  String? _selectedCell;
  String? _selectedVillage;

  List<String> _sectorsForDistrict = [];
  List<String> _cellsForSector = [];
  List<String> _villagesForCell = [];

  // UI state
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _registrationComplete = false;
  String? _errorMessage;

  /// All four provided → full lock (e.g. village leader registering a citizen)
  bool get _locationLocked =>
      widget.prefillDistrict != null &&
      widget.prefillSector != null &&
      widget.prefillCell != null &&
      widget.prefillVillage != null;

  /// District/sector/cell provided but no village → partial lock
  /// (e.g. cell leader registering a village leader: cell is fixed, village is chosen)
  bool get _upperLocationLocked =>
      widget.prefillDistrict != null &&
      widget.prefillSector != null &&
      widget.prefillCell != null &&
      widget.prefillVillage == null;

  final _roles = [
    {'key': 'village_leader', 'label': 'Village Leader'},
    {'key': 'cell_leader', 'label': 'Cell Leader'},
    {'key': 'citizen', 'label': 'Citizen'},
  ];

  /// Get available roles based on current user's permissions
  /// Rwandan Hierarchy: Cell Leader → Village Leader → Citizens
  /// Admin can only monitor, cannot register
  List<Map<String, String>> _getAvailableRoles(String? currentUserRole) {
    if (widget.lockRole) {
      // If role is locked, only show that role
      return _roles.where((r) => r['key'] == widget.lockedRole).toList();
    }

    // If no current user role (shouldn't happen), show citizen only
    if (currentUserRole == null) {
      return _roles.where((r) => r['key'] == 'citizen').toList();
    }

    // Filter roles based on hierarchy
    switch (currentUserRole) {
      case 'cell_leader':
        // Cell Leader can register village leaders and citizens
        return _roles.where((r) => 
          ['village_leader', 'citizen'].contains(r['key'])
        ).toList();
      case 'village_leader':
        // Village Leader can only register citizens
        return _roles.where((r) => r['key'] == 'citizen').toList();
      case 'admin':
        // Admin can only monitor, cannot register
        return [];
      default:
        // Citizens and others cannot register
        return [];
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.lockRole ? widget.lockedRole : 'citizen';

    // Pre-fill location if provided
    if (widget.prefillDistrict != null) {
      _selectedDistrict = widget.prefillDistrict;
      _sectorsForDistrict =
          RwandaLocations.getSectorsForDistrict(widget.prefillDistrict!);
    }
    if (widget.prefillSector != null) {
      _selectedSector = widget.prefillSector;
      _cellsForSector = _selectedDistrict != null
          ? RwandaLocations.getCellsForSector(
              _selectedDistrict!, widget.prefillSector!)
          : [];
    }
    if (widget.prefillCell != null) {
      _selectedCell = widget.prefillCell;
      _villagesForCell =
          (_selectedDistrict != null && _selectedSector != null)
              ? RwandaLocations.getVillagesForCell(
                  _selectedDistrict!, _selectedSector!, widget.prefillCell!)
              : [];
    }
    if (widget.prefillVillage != null) {
      _selectedVillage = widget.prefillVillage;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _phoneCtrl.dispose();
    _nationalIdCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  // ── Cascade handlers ─────────────────────────────────────────────────────

  void _onDistrictChanged(String? district) {
    setState(() {
      _selectedDistrict = district;
      _selectedSector = null;
      _selectedCell = null;
      _selectedVillage = null;
      _sectorsForDistrict = district != null
          ? RwandaLocations.getSectorsForDistrict(district)
          : [];
      _cellsForSector = [];
      _villagesForCell = [];
    });
  }

  void _onSectorChanged(String? sector) {
    setState(() {
      _selectedSector = sector;
      _selectedCell = null;
      _selectedVillage = null;
      _cellsForSector = (sector != null && _selectedDistrict != null)
          ? RwandaLocations.getCellsForSector(_selectedDistrict!, sector)
          : [];
      _villagesForCell = [];
    });
  }

  void _onCellChanged(String? cell) {
    setState(() {
      _selectedCell = cell;
      _selectedVillage = null;
      _villagesForCell =
          (cell != null && _selectedDistrict != null && _selectedSector != null)
              ? RwandaLocations.getVillagesForCell(
                  _selectedDistrict!, _selectedSector!, cell)
              : [];
    });
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  Future<void> _registerUser() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDistrict == null) {
      setState(() => _errorMessage = 'Please select a district');
      return;
    }
    if (_selectedSector == null) {
      setState(() => _errorMessage = 'Please select a sector');
      return;
    }
    if (_selectedCell == null) {
      setState(() => _errorMessage = 'Please select a cell');
      return;
    }
    if (_selectedVillage == null) {
      setState(() => _errorMessage = 'Please select a village');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final authService = context.read<AuthService>();
    final phone = _phoneCtrl.text.trim();
    final username = _usernameCtrl.text.trim();
    final nationalId = _nationalIdCtrl.text.replaceAll('-', '').trim();
    // Generate unique email using NIDA (National ID) to avoid duplicates
    final email = '$nationalId@akagaliconnect.rw'.toLowerCase();

    final error = await authService.register(
      email: email,
      password: _passwordCtrl.text.trim(),
      fullName: _nameCtrl.text.trim(),
      phone: phone,
      nationalId: nationalId,
      role: _selectedRole,
      district: _selectedDistrict,
      sector: _selectedSector,
      cell: _selectedCell,
      village: _selectedVillage,
      username: username,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      final name = _nameCtrl.text.trim();
      
      // Mark registration as complete to show blocking UI
      // This prevents any user interaction while logout is processed
      setState(() {
        _registrationComplete = true;
      });
      
      // Wait for logout to complete and ensure auth state is cleared
      // The auth service signs out the new user for security
      // User must explicitly login to access the new account
      await Future.delayed(const Duration(seconds: 4));
      
      // Additional safety: Verify auth state is actually null before navigating
      // This ensures the logout has fully propagated
      final authService = context.read<AuthService>();
      int verificationAttempts = 0;
      while (authService.firebaseUser != null && verificationAttempts < 5) {
        verificationAttempts++;
        debugPrint('🔐 Verifying logout... Attempt $verificationAttempts/5');
        await Future.delayed(const Duration(milliseconds: 200));
      }
      
      debugPrint('🔐 Auth state verified: ${authService.firebaseUser == null ? '✅ Logged out' : '⚠️ Still logged in'}');
      
      if (mounted) {
        // Navigate to login screen by going to root route
        // SplashScreen will re-evaluate auth state and route accordingly
        Navigator.of(context).pushReplacementNamed('/');
      }
    } else {
      setState(() {
        _errorMessage = error;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // If registration is complete, show blocking success screen
    if (_registrationComplete) {
      // Show blocking success screen - prevents any back navigation or dismissal
      // User cannot proceed until auth state is processed (4 second delay)
      return PopScope(
        canPop: false, // Prevent back button
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    color: AppColors.success,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Registration Successful!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'The account has been created successfully.\n\nRedirecting to login...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.lockRole
              ? widget.lockedRole == 'village_leader'
                  ? 'Register Village Leader'
                  : 'Register Citizen'
              : 'Register User',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Banners ──
              if (_errorMessage != null) _buildBanner(_errorMessage!, isError: true),

              // ── Personal Information ──
              _sectionLabel('Personal Information'),
              const SizedBox(height: 12),
              _buildCard([
                _textField(
                  controller: _nameCtrl,
                  label: 'Full Name *',
                  icon: Icons.person_outline,
                  capitalization: TextCapitalization.words,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Name required' : null,
                ),
                const SizedBox(height: 14),
                _textField(
                  controller: _usernameCtrl,
                  label: 'Username *',
                  icon: Icons.account_circle_outlined,
                  hintText: 'e.g. jdoe2024',
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Username required';
                    if (v.trim().length < 4) return 'Minimum 4 characters';
                    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v.trim())) {
                      return 'Only letters, numbers, special charactersand underscore';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _textField(
                  controller: _phoneCtrl,
                  label: 'Phone Number *',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  hintText: '07xxxxxxxx ',
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Phone required';
                    if (v.trim().length != 10) return 'Must be exactly 10 digits';
                    if (!v.trim().startsWith('07') && !v.trim().startsWith('08')) {
                      return 'Must start with 07 or 08';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                // National ID with NIDA formatter
                TextFormField(
                  controller: _nationalIdCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_NIDAFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'National ID *',
                    hintText: '11XXXXXXXXXXXXXXX',
                    prefixIcon:
                        Icon(Icons.badge_outlined, color: AppColors.primary, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10))),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    counterText: '',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'National ID required';
                    final clean = v.replaceAll('-', '').trim();
                    if (clean.length != 16) return 'Must be exactly 16 digits';
                    if (!RegExp(r'^\d+$').hasMatch(clean)) return 'Digits only';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                // Password
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password *',
                    prefixIcon: const Icon(Icons.lock_outline,
                        color: AppColors.primary, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password required';
                    if (v.length < 6) return 'Minimum 6 characters';
                    return null;
                  },
                ),
              ]),
              const SizedBox(height: 20),

              // ── Role (hidden when locked) ──
              if (!widget.lockRole) ...[
                _sectionLabel('User Role'),
                const SizedBox(height: 12),
                _buildRoleDropdown(),
                const SizedBox(height: 20),
              ],

              // ── Location ──
              _sectionLabel('Location'),
              const SizedBox(height: 4),
              Text(
                _locationLocked
                    ? 'Location pre-filled from your area'
                    : _upperLocationLocked
                        ? 'District, Sector & Cell are fixed to your area — select the Village'
                        : 'Select administrative location (District → Sector → Cell → Village)',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              _buildCard([
                if (_locationLocked) ...[
                  // Read-only locked location display (all 4 fields)
                  _lockedLocationRow(
                      Icons.location_city_outlined, 'District', _selectedDistrict!),
                  const Divider(height: 20),
                  _lockedLocationRow(
                      Icons.map_outlined, 'Sector', _selectedSector!),
                  const Divider(height: 20),
                  _lockedLocationRow(
                      Icons.grid_view_outlined, 'Cell', _selectedCell!),
                  const Divider(height: 20),
                  _lockedLocationRow(
                      Icons.place_outlined, 'Village', _selectedVillage!),
                ] else if (_upperLocationLocked) ...[
                  // District, sector, cell locked — village still selectable
                  _lockedLocationRow(
                      Icons.location_city_outlined, 'District', _selectedDistrict!),
                  const Divider(height: 20),
                  _lockedLocationRow(
                      Icons.map_outlined, 'Sector', _selectedSector!),
                  const Divider(height: 20),
                  _lockedLocationRow(
                      Icons.grid_view_outlined, 'Cell', _selectedCell!),
                  const Divider(height: 20),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedVillage,
                    isExpanded: true,
                    items: _villagesForCell
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedVillage = v),
                    decoration: InputDecoration(
                      labelText: 'Village  *',
                      prefixIcon: const Icon(Icons.place_outlined,
                          color: AppColors.primary, size: 20),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                      hintText: 'Select village',
                    ),
                    validator: (v) => v == null ? 'Select a village' : null,
                  ),
                ] else ...[
                  // District dropdown
                  DropdownButtonFormField<String>(
                    initialValue: _selectedDistrict,
                    isExpanded: true,
                    items: RwandaLocations.getAllDistricts()
                        .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                        .toList(),
                    onChanged: _onDistrictChanged,
                    decoration: InputDecoration(
                      labelText: 'District *',
                      prefixIcon: const Icon(Icons.location_city_outlined,
                          color: AppColors.primary, size: 20),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                    ),
                    validator: (v) => v == null ? 'Select a district' : null,
                  ),
                  const SizedBox(height: 14),

                  // Sector dropdown (enabled only after district)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedSector,
                    isExpanded: true,
                    items: _sectorsForDistrict
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged:
                        _selectedDistrict != null ? _onSectorChanged : null,
                    decoration: InputDecoration(
                      labelText: 'Sector *',
                      prefixIcon: const Icon(Icons.map_outlined,
                          color: AppColors.primary, size: 20),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                      hintText: _selectedDistrict == null
                          ? 'Select district first'
                          : 'Select sector',
                    ),
                    validator: (v) {
                      if (_selectedDistrict == null) return null;
                      return v == null ? 'Select a sector' : null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Cell dropdown (enabled only after sector)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCell,
                    isExpanded: true,
                    items: _cellsForSector
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: _selectedSector != null ? _onCellChanged : null,
                    decoration: InputDecoration(
                      labelText: 'Cell  *',
                      prefixIcon: const Icon(Icons.grid_view_outlined,
                          color: AppColors.primary, size: 20),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                      hintText: _selectedSector == null
                          ? 'Select sector first'
                          : 'Select cell',
                    ),
                    validator: (v) {
                      if (_selectedSector == null) return null;
                      return v == null ? 'Select a cell' : null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Village dropdown (enabled only after cell)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedVillage,
                    isExpanded: true,
                    items: _villagesForCell
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: _selectedCell != null
                        ? (v) => setState(() => _selectedVillage = v)
                        : null,
                    decoration: InputDecoration(
                      labelText: 'Village *',
                      prefixIcon: const Icon(Icons.place_outlined,
                          color: AppColors.primary, size: 20),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                      hintText: _selectedCell == null
                          ? 'Select cell first'
                          : 'Select village',
                    ),
                    validator: (v) {
                      if (_selectedCell == null) return null;
                      return v == null ? 'Select a village' : null;
                    },
                  ),

                  // Location summary preview
                  if (_selectedVillage != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on,
                              color: AppColors.primary, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$_selectedVillage, $_selectedCell, $_selectedSector, $_selectedDistrict',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ]),
              const SizedBox(height: 28),

              // ── Submit button ──
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _registerUser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5))
                      : const Text('Register User',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Widget _sectionLabel(String label) => Text(label,
      style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary));

  Widget _buildCard(List<Widget> children) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _buildRoleDropdown() {
    final authService = context.read<AuthService>();
    final currentUserRole = authService.currentUser?.role;
    final availableRoles = _getAvailableRoles(currentUserRole);

    if (availableRoles.isEmpty) {
      return _buildCard([
        const Padding(
          padding: EdgeInsets.all(8.0),
          child: Text(
            'You do not have permission to register users.',
            style: TextStyle(color: AppColors.error),
          ),
        ),
      ]);
    }

    return _buildCard([
      DropdownButtonFormField<String>(
        initialValue: _selectedRole,
        decoration: InputDecoration(
          labelText: 'Role *',
          prefixIcon: const Icon(
              Icons.admin_panel_settings_outlined,
              color: AppColors.primary,
              size: 20),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10)),
contentPadding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 14),
        ),
        isExpanded: true,
        items: availableRoles
            .map((r) => DropdownMenuItem(
                value: r['key'], child: Text(r['label']!)))
            .toList(),
        onChanged: (v) =>
            setState(() => _selectedRole = v ?? availableRoles.first['key']!),
      ),
    ]);
  }

  Widget _buildBanner(String message, {required bool isError}) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: (isError ? AppColors.error : AppColors.success)
              .withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: (isError ? AppColors.error : AppColors.success)
                  .withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError ? AppColors.error : AppColors.success,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message,
                  style: TextStyle(
                      color: isError ? AppColors.error : AppColors.success,
                      fontSize: 13)),
            ),
          ],
        ),
      );

  Widget _lockedLocationRow(IconData icon, String label, String value) => Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondary)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
            ],
          ),
        ],
      );

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? hintText,
    TextCapitalization capitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon, color: AppColors.primary, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      validator: validator,
    );
  }
}

// ── Rwanda NIDA formatter: XXXX-XXXXXXXXXX-XX (16 digits total) ─────────────
class _NIDAFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Only allow digits
    final digitsOnly =
        newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (digitsOnly.isEmpty) return newValue.copyWith(text: '');
    if (digitsOnly.length > 16) return oldValue;

    // Format: X-XXXX-X-XXXXXXX-X-XX (display with spaces like NIDA card)
    // Simpler: XXXX-XXXXXXXXXX-XX
    String formatted;
    if (digitsOnly.length <= 4) {
      formatted = digitsOnly;
    } else if (digitsOnly.length <= 14) {
      formatted =
          '${digitsOnly.substring(0, 4)}-${digitsOnly.substring(4)}';
    } else {
      formatted =
          '${digitsOnly.substring(0, 4)}-${digitsOnly.substring(4, 14)}-${digitsOnly.substring(14)}';
    }

    return newValue.copyWith(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
