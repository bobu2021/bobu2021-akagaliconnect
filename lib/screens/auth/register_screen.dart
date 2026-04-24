import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/auth_service.dart';
import '../../utils/rwanda_locations.dart';
import '../../utils/theme.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();

  int _currentStep = 0;

  late TextEditingController _nameController;
  late TextEditingController _usernameController;
  late TextEditingController _phoneController;
  late TextEditingController _nationalIdController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;

  String? _selectedDistrict;
  String? _selectedSector;
  String? _selectedCell;
  String? _selectedVillage;

  List<String> _sectorsForDistrict = [];
  List<String> _cellsForSector = [];
  List<String> _villagesForCell = [];

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  bool _agreedToTerms = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _usernameController = TextEditingController();
    _phoneController = TextEditingController();
    _nationalIdController = TextEditingController();
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _nationalIdController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step1Key.currentState!.validate()) {
      setState(() {
        _currentStep = 1;
        _errorMessage = null;
      });
    }
  }

  Future<void> _handleRegister() async {
    if (!(_step2Key.currentState?.validate() ?? false)) return;

    if (!_agreedToTerms) {
      setState(() => _errorMessage = 'Please agree to the Terms and Conditions');
      return;
    }

    if (_selectedDistrict == null ||
        _selectedSector == null ||
        _selectedCell == null ||
        _selectedVillage == null) {
      setState(() => _errorMessage = 'Please select all location fields');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final authService = context.read<AuthService>();
    final nationalId = _nationalIdController.text.replaceAll('-', '').trim();
    // Generate unique email using NIDA (National ID) to avoid duplicates
    final email = '$nationalId@akagaliconnect.rw'.toLowerCase();
    
    final error = await authService.register(
      email: email,
      password: _passwordController.text,
      fullName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      nationalId: nationalId,
      username: _usernameController.text.trim(),
      village: _selectedVillage ?? '',
      cell: _selectedCell ?? '',
      sector: _selectedSector ?? '',
      district: _selectedDistrict ?? '',
    );

    if (!mounted) return;

    if (error == null) {
      Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
    } else {
      setState(() {
        _errorMessage = error;
        _isLoading = false;
      });
    }
  }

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

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 700;
    return Scaffold(
      backgroundColor: Colors.white,
      body: isWide ? _buildWideLayout() : _buildNarrowLayout(),
    );
  }

  Widget _buildWideLayout() {
    return Row(
      children: [
        const Expanded(
          flex: 5,
          child: _LeftPanel(
            title: 'Join Us\nToday!',
            subtitle: 'Please sign in to\naccess your account',
          ),
        ),
        Expanded(
          flex: 6,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _buildFormContent(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNarrowLayout() {
    return Column(
      children: [
        const Expanded(
          flex: 3,
          child: _LeftPanel(
            title: 'Join Us\nToday!',
            subtitle: 'Create your account',
          ),
        ),
        Expanded(
          flex: 7,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius:
                  BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
              child: _buildFormContent(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Step header
        Row(
          children: [
            GestureDetector(
              onTap: _currentStep == 0
                  ? () => Navigator.pop(context)
                  : () => setState(() {
                        _currentStep = 0;
                        _errorMessage = null;
                      }),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(Icons.arrow_back_ios_new,
                    color: AppColors.textSecondary, size: 14),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _currentStep == 0 ? 'Personal Information' : 'Your Location',
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary),
            ),
            const Spacer(),
            Text('${_currentStep + 1}/2',
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 8),
        // Progress bar
        Row(
          children: [
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 4,
                decoration: BoxDecoration(
                  color: _currentStep >= 1
                      ? AppColors.primary
                      : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _currentStep == 0 ? _buildStep1() : _buildStep2(),
        ),
      ],
    );
  }

  // ── Step 1: Personal Information ──
  Widget _buildStep1() {
    return Form(
      key: _step1Key,
      child: Column(
        key: const ValueKey('step1'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_errorMessage != null) ...[
            _buildErrorBanner(),
            const SizedBox(height: 16),
          ],
          _buildSectionLabel('Personal Information'),
          const SizedBox(height: 14),

          // Full Name
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              prefixIcon:
                  Icon(Icons.person_outlined, color: AppColors.primary),
              labelText: 'Full Name',
              hintText: 'Your full name',
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Name is required';
              if ((v?.length ?? 0) < 3) return 'At least 3 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Username
          TextFormField(
            controller: _usernameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              prefixIcon:
                  Icon(Icons.account_circle_outlined, color: AppColors.primary),
              labelText: 'Username (for login)',
              hintText: 'e.g. jdoe2024',
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Username is required';
              if ((v?.length ?? 0) < 4) return 'At least 4 characters';
              if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v!.trim())) {
                return 'Only letters, numbers, and underscore';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Phone
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.number,
            maxLength: 10,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.phone_outlined, color: AppColors.primary),
              labelText: 'Phone Number',
              hintText: '07xxxxxxxx',
              counterText: '',
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Phone is required';
              if ((v?.length ?? 0) != 10) return 'Must be exactly 10 digits';
              if (!v!.startsWith('07') && !v.startsWith('08')) {
                return 'Must start with 07 or 08';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // National ID
          TextFormField(
            controller: _nationalIdController,
            keyboardType: TextInputType.number,
            maxLength: 20,
            textInputAction: TextInputAction.next,
            inputFormatters: [_NIDAFormatter()],
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.badge_outlined, color: AppColors.primary),
              labelText: 'National ID (NIDA)',
              hintText: 'XXXX-XXXXXXXXXX-X',
              counterText: '',
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'National ID is required';
              final clean = v!.replaceAll('-', '');
              if (clean.length != 16) return 'Must be 16 digits';
              if (!RegExp(r'^\d+$').hasMatch(clean)) return 'Digits only';
              return null;
            },
          ),
          const SizedBox(height: 20),

          _buildSectionLabel('Create Password'),
          const SizedBox(height: 14),

          // Password
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              prefixIcon:
                  const Icon(Icons.lock_outlined, color: AppColors.primary),
              labelText: 'Password',
              hintText: 'Min 8 characters',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.textSecondary,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Password is required';
              if ((v?.length ?? 0) < 8) return 'Minimum 8 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Confirm password
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _nextStep(),
            decoration: InputDecoration(
              prefixIcon:
                  const Icon(Icons.lock_outlined, color: AppColors.primary),
              labelText: 'Confirm Password',
              hintText: 'Repeat your password',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.textSecondary,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Please confirm your password';
              if (v != _passwordController.text) return 'Passwords do not match';
              return null;
            },
          ),
          const SizedBox(height: 20),

          // Terms & Conditions
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: _agreedToTerms,
                onChanged: (v) =>
                    setState(() => _agreedToTerms = v ?? false),
                activeColor: AppColors.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: RichText(
                  text: const TextSpan(
                    style: TextStyle(
                        fontSize: 13, color: AppColors.textSecondary),
                    children: [
                      TextSpan(text: 'I agree to the '),
                      TextSpan(
                        text: 'Terms and Conditions',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Next button
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _agreedToTerms ? _nextStep : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Next',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward, size: 18),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Sign in link
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Already have an account? ',
                  style: TextStyle(
                      fontSize: 14, color: AppColors.textSecondary)),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: const Text(
                  'Sign In',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ── Step 2: Location ──
  Widget _buildStep2() {
    return Form(
      key: _step2Key,
      child: Column(
        key: const ValueKey('step2'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_errorMessage != null) ...[
            _buildErrorBanner(),
            const SizedBox(height: 16),
          ],
          _buildSectionLabel('Where do you live?'),
          const SizedBox(height: 4),
          const Text(
            'Select your administrative location',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 18),

          // District
          DropdownButtonFormField<String>(
            initialValue: _selectedDistrict,
            isExpanded: true,
            items: RwandaLocations.getAllDistricts()
                .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                .toList(),
            onChanged: _onDistrictChanged,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.location_city_outlined,
                  color: AppColors.primary),
              labelText: 'District',
            ),
            validator: (v) => v == null ? 'Select a district' : null,
          ),
          const SizedBox(height: 14),

          // Sector
          DropdownButtonFormField<String>(
            initialValue: _selectedSector,
            isExpanded: true,
            items: _sectorsForDistrict
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: _selectedDistrict != null ? _onSectorChanged : null,
            decoration: InputDecoration(
              prefixIcon:
                  const Icon(Icons.map_outlined, color: AppColors.primary),
              labelText: 'Sector (Umurenge)',
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
            validator: (v) {
              if (_selectedDistrict == null) return null;
              return v == null ? 'Select a sector' : null;
            },
          ),
          const SizedBox(height: 14),

          // Cell
          DropdownButtonFormField<String>(
            initialValue: _selectedCell,
            isExpanded: true,
            items: _cellsForSector
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: _selectedSector != null ? _onCellChanged : null,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.grid_view_outlined,
                  color: AppColors.primary),
              labelText: 'Cell (Akagari)',
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
            validator: (v) {
              if (_selectedSector == null) return null;
              return v == null ? 'Select a cell' : null;
            },
          ),
          const SizedBox(height: 14),

          // Village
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
              prefixIcon:
                  const Icon(Icons.place_outlined, color: AppColors.primary),
              labelText: 'Village / Umudugudu',
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
            validator: (v) {
              if (_selectedCell == null) return null;
              return v == null ? 'Select a village' : null;
            },
          ),
          const SizedBox(height: 20),

          // Location summary card
          if (_selectedVillage != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.15)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on,
                      color: AppColors.primary, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your Location',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_selectedVillage, $_selectedCell, $_selectedSector, $_selectedDistrict',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Create Account button
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleRegister,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white)),
                    )
                  : const Text(
                      'Create Account',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600),
                    ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: AppColors.error, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Left decorative panel (shared with login) ─────────────────────────────
class _LeftPanel extends StatelessWidget {
  final String title;
  final String subtitle;
  const _LeftPanel({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF388E3C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(top: -60, left: -60, child: _Circle(180, Colors.white.withValues(alpha: 0.05))),
          Positioned(bottom: -80, right: -80, child: _Circle(260, Colors.white.withValues(alpha: 0.05))),
          Positioned(top: 100, right: -40, child: _Circle(120, Colors.white.withValues(alpha: 0.04))),
          Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
                  ),
                  child: Center(
                    child: Text('A',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.95),
                            fontSize: 30,
                            fontWeight: FontWeight.w900)),
                  ),
                ),
                const SizedBox(height: 32),
                const Text('👋', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 16),
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        height: 1.2)),
                const SizedBox(height: 12),
                Text(subtitle,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 16,
                        height: 1.5)),
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                  child: Text('AkagaliConnect',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  final double size;
  final Color color;
  const _Circle(this.size, this.color);

  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

// NIDA Formatter: XXXX-XXXXXXXXXX-X
class _NIDAFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll('-', '');

    if (text.isEmpty) return newValue.copyWith(text: '');
    if (text.length > 16) return oldValue;

    String formatted;
    if (text.length <= 4) {
      formatted = text;
    } else if (text.length <= 14) {
      formatted = '${text.substring(0, 4)}-${text.substring(4)}';
    } else {
      formatted =
          '${text.substring(0, 4)}-${text.substring(4, 14)}-${text.substring(14)}';
    }

    return newValue.copyWith(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
