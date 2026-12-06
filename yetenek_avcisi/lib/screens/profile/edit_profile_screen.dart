part of 'package:yetenek_avcisi/main.dart';

/// ==========================================
/// PROFİL DÜZENLEME EKRANI
/// Kullanıcı bilgilerini düzenleme
/// ==========================================
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _clubController = TextEditingController();
  final _clubHistoryController = TextEditingController();
  String _selectedRole = 'Futbolcu';
  String? _selectedCity;
  String _preferredFoot = 'Sağ';
  int? _playerId;
  File? _profileImage;
  bool _isLoading = false;
  bool _loadingFutbolProfile = false;
  DateTime? _birthDate;

  /// Sunucudaki durum (puanlar ve analiz bilgisi); yüzde, form doldukça
  /// yerel alanlardan canlı hesaplanır.
  ProfileCompletion? _completion;

  static const _footOptions = ['Sol', 'Sağ', 'İkisi'];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadFutbolProfile();
    _loadCompletion();
    for (final c in [
      _phoneController,
      _heightController,
      _weightController,
      _clubController,
    ]) {
      c.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() {
    if (mounted && _completion != null) setState(() {});
  }

  Future<void> _loadCompletion() async {
    if (currentUserNotifier.value?.role != 'Futbolcu') return;
    try {
      final data = await EngagementApi.profileCompletion();
      if (mounted) setState(() => _completion = data);
    } catch (_) {}
  }

  /// Formdaki değerlere göre anlık tamamlanma durumu.
  Map<String, bool> _liveDone() {
    final user = currentUserNotifier.value;
    bool filled(String text) => text.trim().isNotEmpty;
    return {
      'analysis': _completion?.items
              .any((i) => i.key == 'analysis' && i.done) ??
          false,
      'photo': _profileImage != null ||
          (user?.profileImageUrl ?? '').trim().isNotEmpty,
      'city': (_selectedCity ?? '').trim().isNotEmpty,
      'birth_date': _birthDate != null,
      'phone': filled(_phoneController.text),
      'club': filled(_clubController.text),
      'foot': _preferredFoot.isNotEmpty,
      'height': int.tryParse(_heightController.text.trim()) != null,
      'weight': int.tryParse(_weightController.text.trim()) != null,
    };
  }

  Widget _buildLiveCompletion() {
    final completion = _completion!;
    final done = _liveDone();
    final percent = completion.items
        .where((i) => done[i.key] ?? i.done)
        .fold<int>(0, (sum, i) => sum + i.points)
        .clamp(0, 100);
    final missing = completion.items
        .where((i) => !(done[i.key] ?? i.done))
        .map((i) => i.label)
        .toList();
    return ScoutiqCard(
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ProfileCompletionRing(percent: percent, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profilin %$percent tamamlandı',
                  style: ScoutiqText.title(size: 15, weight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  missing.isEmpty
                      ? 'Hepsi tamam! Kaydet, Keşfet\'te “Profili tam” rozetiyle görün.'
                      : 'Eksik: ${missing.join(', ')}',
                  style: ScoutiqText.body(size: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _footFromApi(String? value) {
    switch (value) {
      case 'Sol':
        return 'Sol';
      case 'Sag':
        return 'Sağ';
      case 'Ikisi':
        return 'İkisi';
      default:
        return 'Sağ';
    }
  }

  String _footToApi(String value) {
    switch (value) {
      case 'Sol':
        return 'Sol';
      case 'Sağ':
        return 'Sag';
      case 'İkisi':
        return 'Ikisi';
      default:
        return 'Sag';
    }
  }

  Future<void> _loadFutbolProfile() async {
    final user = currentUserNotifier.value;
    if (user?.role != 'Futbolcu') return;

    setState(() => _loadingFutbolProfile = true);
    try {
      final data = await BackendApi.fetchMyMultivideoProfile();
      if (!mounted || data == null) return;

      setState(() {
        _playerId = data['player_id'] as int?;
        _selectedCity = data['city'] as String?;
        final height = data['height_cm'];
        final weight = data['weight_kg'];
        _heightController.text = height == null ? '' : '$height';
        _weightController.text = weight == null ? '' : '$weight';
        _clubController.text = '${data['club_name'] ?? ''}'.trim();
        _clubHistoryController.text = '${data['club_history'] ?? ''}'.trim();
        _preferredFoot = _footFromApi(data['preferred_foot'] as String?);
      });
    } catch (e) {
      debugPrint('Futbol profili yuklenemedi: $e');
    } finally {
      if (mounted) setState(() => _loadingFutbolProfile = false);
    }
  }

  void _loadUserData() {
    final user = currentUserNotifier.value;
    if (user != null) {
      _fullNameController.text = user.fullName;
      _phoneController.text = user.phoneNumber ?? '';
      _selectedRole = user.role;
      if (user.birthDate != null) {
        try {
          _birthDate = DateTime.parse(user.birthDate!);
        } catch (_) {}
      }
    }
  }

  int _calculateAge(DateTime birth) {
    final today = DateTime.now();
    int age = today.year - birth.year;
    if (today.month < birth.month ||
        (today.month == birth.month && today.day < birth.day)) age--;
    return age;
  }

  Future<void> _selectBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime.now().subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime(1950),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: kPitchGreen,
            onPrimary: Colors.black,
            surface: kElevatedCard,
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  // Profil fotoğrafı seç
  Future<void> _pickProfileImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      
      if (pickedFile != null) {
        setState(() {
          _profileImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      debugPrint('Fotoğraf seçme hatası: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fotoğraf seçilemedi: $e'),
            backgroundColor: ScoutiqColors.errorContainer,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _clubController.dispose();
    _clubHistoryController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Profil fotoğrafı varsa önce Cloudinary'e yükle, URL al
      String? profileImageUrl;
      if (_profileImage != null) {
        profileImageUrl = await BackendApi.uploadProfilePhoto(_profileImage!.path);
      }
      
      final updatedUser = await BackendApi.updateUserProfile(
        fullName: _fullNameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        profileImageUrl: profileImageUrl,
        birthDate: _birthDate?.toIso8601String(),
      );

      final role = currentUserNotifier.value?.role ?? updatedUser.role;
      if (role == 'Futbolcu') {
        final height = int.tryParse(_heightController.text.trim());
        final weight = int.tryParse(_weightController.text.trim());
        final playerData = await BackendApi.updateMyMultivideoProfile({
          'city': _selectedCity,
          'club_name': _clubController.text.trim().isEmpty ? null : _clubController.text.trim(),
          'club_history':
              _clubHistoryController.text.trim().isEmpty ? null : _clubHistoryController.text.trim(),
          'preferred_foot': _footToApi(_preferredFoot),
          'height_cm': height,
          'weight_kg': weight,
        });
        _playerId = playerData['player_id'] as int?;
      }
      profileCompletionVersion.value++;

      // Global state'i güncelle ve kalıcı olarak kaydet
      currentUserNotifier.value = updatedUser;
      final savedToken = currentAccessTokenNotifier.value ?? '';
      await SessionStore.save(AuthSession(accessToken: savedToken, user: updatedUser));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBars.successWithIcon('Profil bilgileriniz güncellendi'),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Güncelleme başarısız: $e'),
            backgroundColor: ScoutiqColors.errorContainer,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = currentUserNotifier.value;

    return Scaffold(
      backgroundColor: kScaffoldDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Profili Düzenle',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profil Fotoğrafı (Tıklanabilir)
                Center(
                  child: GestureDetector(
                    onTap: _pickProfileImage,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        gradient: _profileImage == null && user?.profileImageUrl == null
                            ? LinearGradient(
                                colors: [
                                  kPitchGreen.withValues(alpha: 0.3),
                                  kPitchGreen.withValues(alpha: 0.1),
                                ],
                              )
                            : null,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: kPitchGreen.withValues(alpha: 0.5),
                          width: 2,
                        ),
                        image: _profileImage != null
                            ? DecorationImage(
                                image: FileImage(_profileImage!),
                                fit: BoxFit.cover,
                              )
                            : (user?.profileImageUrl != null
                                ? DecorationImage(
                                    image: user!.profileImageUrl!.startsWith('http')
                                        ? NetworkImage(user.profileImageUrl!)
                                        : FileImage(File(user.profileImageUrl!)),
                                    fit: BoxFit.cover,
                                  )
                                : null),
                      ),
                      child: _profileImage == null && user?.profileImageUrl == null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    (user?.fullName ?? '?').substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 40,
                                      fontWeight: FontWeight.bold,
                                      color: kPitchGreen,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Icon(
                                    Icons.camera_alt,
                                    size: 16,
                                    color: kPitchGreen.withValues(alpha: 0.7),
                                  ),
                                ],
                              ),
                            )
                          : Center(
                              child: Icon(
                                Icons.camera_alt,
                                size: 24,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (_completion != null) ...[
                  _buildLiveCompletion(),
                  const SizedBox(height: 24),
                ],

                if (user?.role == 'Futbolcu') ...[
                  _buildFutbolProfileSection(),
                  const SizedBox(height: 28),
                  _buildSectionHeader('Hesap Bilgileri', Icons.person_outline),
                  const SizedBox(height: 16),
                ],

                _buildAccountFields(),

                const SizedBox(height: 40),

                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPitchGreen,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                            ),
                          )
                        : const Text(
                            'Kaydet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: kPitchGreen, size: 22),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildFutbolProfileSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.sports_soccer, color: kPitchGreen, size: 22),
            const SizedBox(width: 8),
            const Text(
              'Futbol Profili',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (_loadingFutbolProfile) ...[
              const SizedBox(width: 12),
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: kPitchGreen),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        _buildCityDropdown(),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                controller: _heightController,
                label: 'Boy (cm)',
                icon: Icons.height,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField(
                controller: _weightController,
                label: 'Kilo (kg)',
                icon: Icons.monitor_weight_outlined,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildTextField(
          controller: _clubController,
          label: 'Kulüp',
          icon: Icons.shield_outlined,
        ),
        const SizedBox(height: 20),
        _buildFootDropdown(),
        const SizedBox(height: 20),
        _buildTextField(
          controller: _clubHistoryController,
          label: 'Kulüp geçmişi',
          icon: Icons.history_edu,
          maxLines: 3,
        ),
      ],
    );
  }

  Widget _buildCityDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Şehir',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: kElevatedCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButtonFormField<String?>(
              value: _selectedCity,
              isExpanded: true,
              dropdownColor: kElevatedCard,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white.withValues(alpha: 0.75)),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.location_city_outlined, color: kPitchGreen),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                hintText: 'Şehir seçin',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    'Belirtilmedi',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                  ),
                ),
                ...TurkishCities.all.map(
                  (city) => DropdownMenuItem<String?>(value: city, child: Text(city)),
                ),
              ],
              onChanged: (value) => setState(() => _selectedCity = value),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFootDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ayak tercihi',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: kElevatedCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButtonFormField<String>(
              value: _preferredFoot,
              isExpanded: true,
              dropdownColor: kElevatedCard,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white.withValues(alpha: 0.75)),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.directions_run_outlined, color: kPitchGreen),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              ),
              items: _footOptions
                  .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _preferredFoot = v);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAccountFields() {
    final user = currentUserNotifier.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTextField(
          controller: _fullNameController,
          label: 'Ad Soyad',
          icon: Icons.person_outline,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Ad soyad gereklidir';
            }
            return null;
          },
        ),
        const SizedBox(height: 20),
        _buildReadOnlyField(
          label: 'E-posta',
          value: user?.email ?? '',
          icon: Icons.email_outlined,
        ),
        const SizedBox(height: 20),
        _buildTextField(
          controller: _phoneController,
          label: 'Telefon Numarası',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 20),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Doğum Tarihi',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _selectBirthDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: kElevatedCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cake_rounded,
                      color: _birthDate != null ? kPitchGreen : Colors.white54,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _birthDate != null
                            ? '${_birthDate!.day.toString().padLeft(2, '0')}.${_birthDate!.month.toString().padLeft(2, '0')}.${_birthDate!.year}  (${_calculateAge(_birthDate!)} yaş)'
                            : 'Seçmek için tıklayın',
                        style: TextStyle(
                          color: _birthDate != null ? Colors.white : Colors.white38,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const Icon(Icons.calendar_month_rounded, color: Colors.white38, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: kElevatedCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            maxLines: maxLines,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: kPitchGreen),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: kPitchGreen, width: 1),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
          ),
          child: TextFormField(
            initialValue: value,
            readOnly: true,
            enabled: false,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 15,
            ),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: Colors.grey.withValues(alpha: 0.5)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'E-posta adresi değiştirilemez',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.55),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildRoleSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mevki (Rol)',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: kElevatedCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButtonFormField<String>(
              value: _selectedRole,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.sports_soccer, color: kPitchGreen),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              dropdownColor: kElevatedCard,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              icon: Icon(Icons.arrow_drop_down, color: kPitchGreen),
              items: ['Futbolcu', 'Scout'].map((role) {
                return DropdownMenuItem(
                  value: role,
                  child: Text(role),
                );
              }).toList(),
              onChanged: (value) {
                setState(() => _selectedRole = value!);
              },
            ),
          ),
        ),
      ],
    );
  }
}
