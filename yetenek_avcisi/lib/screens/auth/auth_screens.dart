part of 'package:yetenek_avcisi/main.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    // Yalnızca doğrulama derlemeleri: --dart-define=DEMO_AUTOLOGIN=player|scout
    const auto = String.fromEnvironment('DEMO_AUTOLOGIN');
    if (kDemoMode && auto.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _demoLogin(auto == 'scout' ? kDemoScoutEmail : kDemoPlayerEmail),
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Bu ekran [SessionRouter] dışında (kayıt, OTP veya hesap silme sonrası)
  /// açıldıysa oturum değişimini kimse dinlemez; girişten sonra yönlendir.
  void _enterAppIfStandalone() {
    if (!mounted) return;
    if (context.findAncestorWidgetOfExactType<SessionRouter>() != null) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SessionRouter()),
      (route) => false,
    );
  }

  /// Demo sürümü: hazır hesapla tek dokunuşta giriş.
  Future<void> _demoLogin(String email) async {
    _emailController.text = email;
    _passwordController.text = kDemoPassword;
    await _submitLogin();
  }

  Future<void> _submitLogin() async {
    if (_submitting) return;
    final l = L10nScope.of(context);
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final messenger = ScaffoldMessenger.of(context);

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (email.isEmpty || !emailRegex.hasMatch(email)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Geçerli bir e-posta adresi giriniz.'),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    if (password.isEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.pleaseFillFields),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final session = await BackendApi.login(email: email, password: password);
      await SessionStore.save(session);
      currentUserNotifier.value = session.user;
      currentAccessTokenNotifier.value = session.accessToken;
      _enterAppIfStandalone();
    } on ApiException catch (e) {
      if (mounted) {
        if (e.statusCode == 403) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Lütfen önce e-posta adresinizi doğrulayın.'),
              backgroundColor: ScoutiqColors.warningContainer,
            ),
          );
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OtpVerificationScreen(
                email: email,
                password: password,
                isSocialLogin: false,
                autoResendOnLoad: true,
                onVerificationComplete: () {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
              ),
            ),
          );
          return;
        }
        
        String errorMsg = e.message;
        if (e.statusCode == 401) errorMsg = 'E-posta veya şifre hatalı.';
        if (e.statusCode == 404) errorMsg = 'Kullanıcı bulunamadı.';

        messenger.showSnackBar(
          SnackBar(content: Text(errorMsg), backgroundColor: ScoutiqColors.errorContainer),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(_friendlyLoginError(e)),
            backgroundColor: ScoutiqColors.errorContainer,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _submitting = true);

    try {
      if (provider == 'google') {
        final googleSignIn = GoogleSignIn(
          clientId: '205838843244-fvd7tqaq952gj7nmi7ffga5243chlilf.apps.googleusercontent.com',
          scopes: ['email', 'profile'],
        );

        final googleUser = await googleSignIn.signIn();
        if (googleUser == null) {
          setState(() => _submitting = false);
          return;
        }

        final email = googleUser.email;
        final fullName = googleUser.displayName ?? email.split('@').first;
        final providerId = googleUser.id;

        if (!mounted) return;

        final result = await BackendApi.socialLogin(
          provider: 'google',
          email: email,
          fullName: fullName,
          providerId: providerId,
        );

        debugPrint('[SOCIAL LOGIN] status=${result.status}, hasSession=${result.session != null}');

        if (!mounted) return;

        if (result.isComplete && result.session != null) {
          await SessionStore.save(result.session!);
          debugPrint('[LOGIN SOCIAL] Setting currentUserNotifier, isVerified=${result.session!.user.isVerified}');
          currentAccessTokenNotifier.value = result.session!.accessToken;
          currentUserNotifier.value = result.session!.user;
          _enterAppIfStandalone();
          // SessionRouter otomatik MainScreen'e geçirecek
        } else if (result.isIncomplete) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CompleteProfileScreen(
                email: email,
                fullName: fullName,
                provider: 'google',
                providerId: providerId,
              ),
            ),
          );
        } else {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Sunucudan beklenmeyen bir yanıt geldi.'),
              backgroundColor: ScoutiqColors.errorContainer,
            ),
          );
        }
      } else if (provider == 'apple') {
        final credential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
        );

        final appleProviderId = credential.userIdentifier?.trim() ?? '';
        if (appleProviderId.isEmpty) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Apple kimliği alınamadı. Lütfen tekrar deneyin.'),
              backgroundColor: ScoutiqColors.errorContainer,
            ),
          );
          return;
        }

        final appleEmail = SocialAuthHelper.resolveAppleEmailForApi(credential);
        final appleFullName = SocialAuthHelper.resolveAppleFullName(credential);

        if (!mounted) return;

        final result = await BackendApi.socialLogin(
          provider: 'apple',
          email: appleEmail,
          fullName: appleFullName,
          providerId: appleProviderId,
        );

        if (!mounted) return;

        if (result.isComplete && result.session != null) {
          await SessionStore.save(result.session!);
          currentAccessTokenNotifier.value = result.session!.accessToken;
          currentUserNotifier.value = result.session!.user;
          _enterAppIfStandalone();
        } else if (result.isIncomplete) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CompleteProfileScreen(
                email: result.email ?? appleEmail,
                fullName: result.fullName ?? appleFullName,
                provider: 'apple',
                providerId: appleProviderId,
              ),
            ),
          );
        } else {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Sunucudan beklenmeyen bir yanıt geldi.'),
              backgroundColor: ScoutiqColors.errorContainer,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[LOGIN SOCIAL] ERROR: $e');
      if (mounted) {
        final msg = _friendlyLoginError(e);
        messenger.showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: ScoutiqColors.errorContainer,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _friendlyLoginError(Object e) {
    final raw = e.toString();
    if (raw.contains('Connection refused') || raw.contains('127.0.0.1:8000')) {
      return 'Sunucuya bağlanılamadı. Uygulamayı prod API ile çalıştırın veya yerel backend\'i (port 8000) başlatın.';
    }
    if (e is ApiException) return e.message;
    return 'Giriş yapılamadı. Lütfen tekrar deneyin.';
  }

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);

    return Scaffold(
      body: ScoutiqBackdrop(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthBrandRow(),
                      const SizedBox(height: 36),
                      Text(
                        l.en ? 'Welcome back' : 'Tekrar hoş geldin',
                        style: ScoutiqText.display(size: 32),
                      ),
                      const SizedBox(height: 10),
                      Text(l.loginSubtitle, style: ScoutiqText.body(size: 15)),
                      if (kDemoMode) ...[
                        const SizedBox(height: 22),
                        _DemoAccessCard(
                          busy: _submitting,
                          onPick: _demoLogin,
                        ),
                      ],
                      const SizedBox(height: 32),
                      AuthTextField(
                        controller: _emailController,
                        hintText: l.en ? 'Email' : 'E-posta',
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: Icons.mail_outline_rounded,
                      ),
                      const SizedBox(height: 12),
                      AuthTextField(
                        controller: _passwordController,
                        hintText: l.password,
                        obscureText: _obscurePassword,
                        prefixIcon: Icons.lock_outline_rounded,
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(
                              () => _obscurePassword = !_obscurePassword,
                            );
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                            color: ScoutiqColors.textMuted,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ForgotPasswordScreen(),
                              ),
                            );
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: ScoutiqColors.textSecondary,
                          ),
                          child: Text(l.forgotPassword),
                        ),
                      ),
                      const SizedBox(height: 10),
                      GlowPrimaryButton(
                        label: l.login,
                        isLoading: _submitting,
                        onTap: _submitLogin,
                      ),
                      const SizedBox(height: 28),
                      AuthDividerLabel(
                        label: l.en ? 'or continue with' : 'veya şununla devam et',
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: AuthSocialButton(
                              icon: FontAwesomeIcons.apple,
                              label: 'Apple',
                              onTap: _submitting
                                  ? null
                                  : () => _handleSocialLogin('apple'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AuthSocialButton(
                              icon: FontAwesomeIcons.google,
                              label: 'Google',
                              onTap: _submitting
                                  ? null
                                  : () => _handleSocialLogin('google'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            l.noAccount,
                            style: ScoutiqText.body(size: 14.5),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const RegisterScreen(),
                                ),
                              );
                            },
                            child: Text(
                              l.register,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Giriş / kayıt ekranlarının üstündeki logo + marka adı.
class AuthBrandRow extends StatelessWidget {
  const AuthBrandRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: ScoutiqShadows.glow(),
          ),
          child: const ScoutiqLogoMark(size: 48),
        ),
        const SizedBox(width: 12),
        Text(
          AppConstants.appName,
          style: ScoutiqText.title(size: 21, weight: FontWeight.w800),
        ),
      ],
    );
  }
}

class AuthDividerLabel extends StatelessWidget {
  const AuthDividerLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: ScoutiqText.body(size: 12.5, color: ScoutiqColors.textMuted),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class AuthSocialButton extends StatelessWidget {
  const AuthSocialButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
        side: const BorderSide(color: ScoutiqColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(icon, size: 18, color: ScoutiqColors.textPrimary),
          const SizedBox(width: 10),
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _referralCodeController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _submitting = false;
  bool _acceptedPrivacyPolicy = false;
  String _selectedRole = 'Scout';
  DateTime? _birthDate;
  String? _emailError;
  int _passwordStrength = 0;

  static int _getPasswordStrength(String pwd) {
    if (pwd.isEmpty) return 0;
    int score = 0;
    if (pwd.length >= 8) score++;
    if (pwd.contains(RegExp(r'[A-Z]'))) score++;
    if (pwd.contains(RegExp(r'[0-9]'))) score++;
    if (pwd.contains(RegExp(r'[!@#\$%^&*]'))) score++;
    if (score <= 1) return 1;
    if (score <= 2) return 2;
    return 3;
  }

  static final _emailRegex = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,4}$');

  Future<void> _loadPendingReferralCode() async {
    final code = await DeepLinkService.peekPendingInvite();
    if (code != null && code.trim().isNotEmpty && mounted) {
      _referralCodeController.text = code.trim().toUpperCase();
    }
  }

  Widget _buildPasswordStrengthBar() {
    const labels = ['', 'Zayıf', 'Orta', 'Güçlü'];
    const colors = [
      Colors.transparent,
      ScoutiqColors.error,
      ScoutiqColors.warning,
      ScoutiqColors.primary,
    ];
    final c = colors[_passwordStrength];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          ...List.generate(
            3,
            (i) => Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 4,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                  color: i < _passwordStrength ? c : ScoutiqColors.surfaceLight,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 44,
            child: Text(
              labels[_passwordStrength],
              textAlign: TextAlign.right,
              style: ScoutiqText.label(size: 11.5, color: c),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleOption({
    required String value,
    required String label,
    required IconData icon,
  }) {
    final selected = _selectedRole == value;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selectedRole = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 46,
          decoration: BoxDecoration(
            color: selected
                ? ScoutiqColors.primary.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? ScoutiqColors.primary.withValues(alpha: 0.5)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? ScoutiqColors.primary
                    : ScoutiqColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: ScoutiqText.label(
                  size: 14.5,
                  weight: FontWeight.w700,
                  color: selected
                      ? ScoutiqColors.primary
                      : ScoutiqColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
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

  @override
  void initState() {
    super.initState();
    _loadPendingReferralCode();
    _emailController.addListener(() {
      final email = _emailController.text.trim();
      setState(() {
        if (email.isEmpty || _emailRegex.hasMatch(email)) {
          _emailError = null;
        } else {
          _emailError = 'Geçerli bir e-posta adresi girin';
        }
      });
    });
    _passwordController.addListener(() {
      setState(() {
        _passwordStrength = _getPasswordStrength(_passwordController.text);
      });
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _referralCodeController.dispose();
    super.dispose();
  }

  Future<void> _submitRegistration() async {
    if (_submitting) return;
    final l = L10nScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    // 🛡️ GİZLİLİK POLİTİKASI KONTROLÜ
    if (!_acceptedPrivacyPolicy) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lütfen devam etmek için Gizlilik Politikasını kabul edin.'),
          backgroundColor: ScoutiqColors.errorContainer,
        ),
      );
      return;
    }

    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final pwd = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    final phoneRegex = RegExp(r'^[0-9]+$');

    if (fullName.isEmpty || email.isEmpty || phone.isEmpty || pwd.isEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.pleaseFillFields),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    if (!emailRegex.hasMatch(email)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Geçerli bir e-posta adresi giriniz.'),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    if (!phoneRegex.hasMatch(phone) || phone.length != 10 || !phone.startsWith('5')) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Telefon numarası 5 ile başlamalı ve 10 haneli olmalıdır. Örn: 5454117205'),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    if (_birthDate == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lütfen doğum tarihinizi seçin.'),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    if (pwd != confirm) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.passwordMismatch),
          backgroundColor: ScoutiqColors.warningContainer,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final manualReferral = _referralCodeController.text.trim();
      final pendingReferral = await DeepLinkService.consumePendingInvite();
      final referralCode = manualReferral.isNotEmpty
          ? manualReferral
          : pendingReferral;
      await BackendApi.register(
        fullName: fullName,
        email: email,
        password: pwd,
        role: _selectedRole,
        phoneNumber: phone,
        birthDate: _birthDate!.toIso8601String(),
        age: _calculateAge(_birthDate!),
        referralCode:
            _selectedRole == 'Scout' ? referralCode : null,
      );
      
      if (!mounted) return;
      
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => OtpVerificationScreen(
            email: email,
            password: pwd,
            isSocialLogin: false,
            autoResendOnLoad: false,
            onVerificationComplete: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: ScoutiqColors.errorContainer),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(l.errorGeneric(e)), backgroundColor: ScoutiqColors.errorContainer),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // Sosyal medya ile giriş/kayıt işleyici - Gizlilik Politikası Korumalı
  Future<void> _handleSocialLogin(String provider) async {
    final messenger = ScaffoldMessenger.of(context);
    
    // 🛡️ GİZLİLİK POLİTİKASI KONTROLÜ
    if (!_acceptedPrivacyPolicy) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lütfen devam etmek için Gizlilik Politikasını kabul edin.'),
          backgroundColor: ScoutiqColors.errorContainer,
        ),
      );
      return;
    }
    
    setState(() => _submitting = true);

    try {
      if (provider == 'google') {
        final googleSignIn = GoogleSignIn(
          clientId: '205838843244-fvd7tqaq952gj7nmi7ffga5243chlilf.apps.googleusercontent.com',
          scopes: ['email', 'profile'],
        );

        final googleUser = await googleSignIn.signIn();
        if (googleUser == null) {
          setState(() => _submitting = false);
          return;
        }

        final email = googleUser.email;
        final fullName = googleUser.displayName ?? email.split('@').first;
        final providerId = googleUser.id;

        if (!mounted) return;

        final result = await BackendApi.socialLogin(
          provider: 'google',
          email: email,
          fullName: fullName,
          providerId: providerId,
        );

        debugPrint('[SOCIAL LOGIN] status=${result.status}, hasSession=${result.session != null}');

        if (!mounted) return;

        if (result.isComplete && result.session != null) {
          await SessionStore.save(result.session!);
          debugPrint('[REGISTER SOCIAL] Setting currentUserNotifier, isVerified=${result.session!.user.isVerified}');
          currentAccessTokenNotifier.value = result.session!.accessToken;
          currentUserNotifier.value = result.session!.user;
          // Stack'i tamamen temizle → SessionRouter → MainScreen
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const SessionRouter()),
              (route) => false,
            );
          }
        } else if (result.isIncomplete) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CompleteProfileScreen(
                email: email,
                fullName: fullName,
                provider: 'google',
                providerId: providerId,
              ),
            ),
          );
        } else {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Sunucudan beklenmeyen bir yanıt geldi.'),
              backgroundColor: ScoutiqColors.errorContainer,
            ),
          );
        }
      } else if (provider == 'apple') {
        final credential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
        );

        final appleProviderId = credential.userIdentifier?.trim() ?? '';
        if (appleProviderId.isEmpty) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Apple kimliği alınamadı. Lütfen tekrar deneyin.'),
              backgroundColor: ScoutiqColors.errorContainer,
            ),
          );
          return;
        }

        final appleEmail = SocialAuthHelper.resolveAppleEmailForApi(credential);
        final appleFullName = SocialAuthHelper.resolveAppleFullName(credential);

        if (!mounted) return;

        final result = await BackendApi.socialLogin(
          provider: 'apple',
          email: appleEmail,
          fullName: appleFullName,
          providerId: appleProviderId,
        );

        if (!mounted) return;

        if (result.isComplete && result.session != null) {
          await SessionStore.save(result.session!);
          currentAccessTokenNotifier.value = result.session!.accessToken;
          currentUserNotifier.value = result.session!.user;
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const SessionRouter()),
              (route) => false,
            );
          }
        } else if (result.isIncomplete) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CompleteProfileScreen(
                email: result.email ?? appleEmail,
                fullName: result.fullName ?? appleFullName,
                provider: 'apple',
                providerId: appleProviderId,
              ),
            ),
          );
        } else {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Sunucudan beklenmeyen bir yanıt geldi.'),
              backgroundColor: ScoutiqColors.errorContainer,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[REGISTER SOCIAL] ERROR: $e');
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Bir hata oluştu: $e'),
            backgroundColor: ScoutiqColors.errorContainer,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);
    final birth = _birthDate;
    final fieldText = ScoutiqText.body(
      size: 15.5,
      color: ScoutiqColors.textPrimary,
      weight: FontWeight.w500,
      height: 1.25,
    );
    Widget eye(bool obscured, VoidCallback onTap) => IconButton(
          onPressed: onTap,
          icon: Icon(
            obscured
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 20,
            color: ScoutiqColors.textMuted,
          ),
        );

    return Scaffold(
      body: ScoutiqBackdrop(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: SafeArea(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              children: [
                const AuthBrandRow(),
                const SizedBox(height: 30),
                Text(
                  l.registerTitle2(_selectedRole),
                  style: ScoutiqText.display(size: 30),
                ),
                const SizedBox(height: 10),
                Text(l.registerSubtitle, style: ScoutiqText.body(size: 15)),
                const SizedBox(height: 26),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: ScoutiqColors.surface,
                    borderRadius: BorderRadius.circular(ScoutiqRadii.button),
                    border: Border.all(color: ScoutiqColors.border),
                  ),
                  child: Row(
                    children: [
                      _buildRoleOption(
                        value: 'Scout',
                        label: l.scout,
                        icon: Icons.visibility_outlined,
                      ),
                      const SizedBox(width: 4),
                      _buildRoleOption(
                        value: 'Futbolcu',
                        label: l.player,
                        icon: Icons.sports_soccer_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _fullNameController,
                  hintText: l.fullName,
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  prefixIcon: Icons.person_outline_rounded,
                ),
                if (_selectedRole == 'Scout') ...[
                  const SizedBox(height: 12),
                  AuthTextField(
                    controller: _referralCodeController,
                    hintText: 'Davet kodu (isteğe bağlı)',
                    textCapitalization: TextCapitalization.characters,
                    prefixIcon: Icons.card_giftcard_outlined,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                    child: Text(
                      'Sizi davet eden scout\'un kodunu girin veya davet linkiyle geldiyseniz otomatik dolar.',
                      style: ScoutiqText.body(
                        size: 12,
                        color: ScoutiqColors.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _emailController,
                  hintText: l.en ? 'Email' : 'E-posta',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.mail_outline_rounded,
                ),
                if (_emailError != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                    child: Text(
                      _emailError!,
                      style: ScoutiqText.body(
                        size: 12,
                        color: ScoutiqColors.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _phoneController,
                  hintText: l.phoneHint,
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_iphone_rounded,
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _selectBirthDate,
                  borderRadius: BorderRadius.circular(ScoutiqRadii.button),
                  child: InputDecorator(
                    isEmpty: birth == null,
                    decoration: const InputDecoration(
                      hintText: 'Doğum Tarihi *',
                      prefixIcon: Icon(Icons.cake_outlined, size: 20),
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: birth == null
                        ? null
                        : Text(
                            '${birth.day.toString().padLeft(2, '0')}.${birth.month.toString().padLeft(2, '0')}.${birth.year}  ·  ${_calculateAge(birth)} yaş',
                            style: fieldText,
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _passwordController,
                  hintText: l.password,
                  obscureText: _obscurePassword,
                  prefixIcon: Icons.lock_outline_rounded,
                  suffixIcon: eye(
                    _obscurePassword,
                    () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                if (_passwordStrength > 0) ...[
                  const SizedBox(height: 8),
                  _buildPasswordStrengthBar(),
                ],
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _confirmPasswordController,
                  hintText: l.confirmPassword,
                  obscureText: _obscureConfirmPassword,
                  prefixIcon: Icons.verified_user_outlined,
                  suffixIcon: eye(
                    _obscureConfirmPassword,
                    () => setState(
                      () => _obscureConfirmPassword = !_obscureConfirmPassword,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Checkbox(
                      value: _acceptedPrivacyPolicy,
                      onChanged: (value) {
                        setState(() => _acceptedPrivacyPolicy = value ?? false);
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const PrivacyPolicyScreen(),
                            ),
                          );
                        },
                        child: Text.rich(
                          TextSpan(
                            style: ScoutiqText.body(size: 13),
                            children: [
                              const TextSpan(text: 'Gizlilik Politikasını '),
                              TextSpan(
                                text: 'okudum ve kabul ediyorum',
                                style: ScoutiqText.label(
                                  size: 13,
                                  color: ScoutiqColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GlowPrimaryButton(
                  label: l.signUp,
                  isLoading: _submitting,
                  onTap: _acceptedPrivacyPolicy
                      ? () => _submitRegistration()
                      : null,
                ),
                const SizedBox(height: 26),
                AuthDividerLabel(
                  label: l.en ? 'or sign up with' : 'veya şununla kaydol',
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AuthSocialButton(
                        icon: FontAwesomeIcons.apple,
                        label: 'Apple',
                        onTap: _submitting
                            ? null
                            : () => _handleSocialLogin('apple'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AuthSocialButton(
                        icon: FontAwesomeIcons.google,
                        label: 'Google',
                        onTap: _submitting
                            ? null
                            : () => _handleSocialLogin('google'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(l.haveAccount, style: ScoutiqText.body(size: 14.5)),
                    TextButton(
                      onPressed: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                        );
                      },
                      child: Text(
                        l.login,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.prefixIcon,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final IconData? prefixIcon;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      style: ScoutiqText.body(
        size: 15.5,
        color: ScoutiqColors.textPrimary,
        weight: FontWeight.w500,
        height: 1.25,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
        suffixIcon: suffixIcon,
      ),
    );
  }
}

class GlowPrimaryButton extends StatelessWidget {
  const GlowPrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return ScoutiqPrimaryButton(label: label, onTap: onTap, loading: isLoading);
  }
}


/// Demo sürümünde girişin üstünde: oyuncu ya da scout olarak gez.
class _DemoAccessCard extends StatelessWidget {
  const _DemoAccessCard({required this.busy, required this.onPick});

  final bool busy;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, String title, String subtitle, String email) {
      return Expanded(
        child: ScoutiqCard(
          onTap: busy ? null : () => onPick(email),
          radius: 18,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: ScoutiqColors.primary, size: 22),
              const SizedBox(height: 10),
              Text(title, style: ScoutiqText.title(size: 15)),
              const SizedBox(height: 2),
              Text(subtitle, style: ScoutiqText.body(size: 12)),
            ],
          ),
        ),
      );
    }

    return ScoutiqCard(
      gradient: ScoutiqGradients.hero,
      borderColor: ScoutiqColors.primary.withValues(alpha: 0.3),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ScoutiqTag(
                label: 'DEMO',
                icon: Icons.play_circle_outline_rounded,
                color: ScoutiqColors.primary,
                dense: true,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Örnek verilerle gez, sunucuya bağlanmaz.',
                  style: ScoutiqText.body(size: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              option(Icons.sports_soccer_rounded, 'Oyuncu olarak', 'Arda Yıldız', kDemoPlayerEmail),
              const SizedBox(width: 10),
              option(Icons.visibility_outlined, 'Scout olarak', 'Selim Arslan', kDemoScoutEmail),
            ],
          ),
        ],
      ),
    );
  }
}
