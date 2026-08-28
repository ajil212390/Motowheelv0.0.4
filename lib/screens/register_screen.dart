import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'splash_screen.dart' show kBgImageAsset;

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _agreedToTerms = false;
  bool _isLoading = false;

  final _usernameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _companyNameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeIn);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero)
        .animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _usernameCtrl.dispose();
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    _companyNameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = true}) {
    if (!mounted) return;
    final accent = isError ? const Color(0xFFFF6B6B) : AppTheme.primaryBlue;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        duration: const Duration(seconds: 4),
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        padding: EdgeInsets.zero,
        content: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
              decoration: BoxDecoration(
                color: const Color(0xFF11141C).withOpacity(0.88),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.12), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: accent.withOpacity(0.25),
                    blurRadius: 24,
                    spreadRadius: -4,
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isError ? Icons.priority_high_rounded : Icons.check_rounded,
                      color: accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => messenger.hideCurrentSnackBar(),
                    icon: Icon(Icons.close_rounded,
                        color: Colors.white.withOpacity(0.4), size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    splashRadius: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleCreateAccount() async {
    if (_isLoading) return;

    final username = _usernameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    final password = _passwordCtrl.text;
    final confirmPassword = _confirmPassCtrl.text;

    if (username.isEmpty || phone.isEmpty || pin.isEmpty) {
      _showSnack('Please fill in your username, phone number and pin code.');
      return;
    }
    if (password.isEmpty || password != confirmPassword) {
      _showSnack('Passwords do not match.');
      return;
    }
    if (!_agreedToTerms) {
      _showSnack('Please agree to the Terms and Conditions to continue.');
      return;
    }

    setState(() => _isLoading = true);

    // Validate phone number uniqueness
    final usersResult = await ApiService.getAllUsers();
    if (usersResult.success && usersResult.data != null) {
      final exists = usersResult.data!.any((user) {
        final existingPhone = user['vehicleUserPhoneNumber']?.toString() ??
            user['vehicleuserPhoneNumber']?.toString() ??
            user['phoneNumber']?.toString() ??
            '';
        return existingPhone == phone;
      });
      if (exists) {
        setState(() => _isLoading = false);
        _showSnack('An account with this phone number already exists.');
        return;
      }
    }

    final result = await ApiService.signup(
      phoneNumber: phone,
      name: username,
      password: password,
      pincode: pin,
      associationName: _companyNameCtrl.text.trim(),
      associationNumber: '',
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      _showSnack('Account created successfully. Please sign in.',
          isError: false);
      Navigator.pushReplacementNamed(context, '/login');
    } else {
      _showSnack(result.message ?? 'Signup failed. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ── Background Image ──────────────────────────────
            Image.asset(
              kBgImageAsset,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),

            // ── Dark Gradient Overlay ─────────────────────────────
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.2),
                    Colors.black.withOpacity(0.6),
                    Colors.black.withOpacity(0.9),
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),

            // ── Main UI ───────────────────────────────────────────
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: Column(
                    children: [
                      // Back button (fixed, outside glass card)
                      Align(
                        alignment: Alignment.topLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 20, top: 10),
                          child: GestureDetector(
                            onTap: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushReplacementNamed(context, '/start');
                              }
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    border: Border.all(
                                        color: Colors.white.withOpacity(0.2),
                                        width: 1.2),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.arrow_back_ios_new,
                                      color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // ── Glass Card ─────────────────────────────
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            16,
                            24,
                            24 + MediaQuery.of(context).viewInsets.bottom,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(32),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(32),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.25),
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 30,
                                      spreadRadius: 5,
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // ── Fixed Header ───────────────
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(28, 28, 28, 16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Create Account',
                                            style: TextStyle(
                                              fontSize: 32,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                              letterSpacing: -0.5,
                                              height: 1.2,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Join the MotorWheel family',
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: Color.fromRGBO(255, 255, 255, 0.95),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // ── Scrollable Form ─────────────
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.translucent,
                                        onTap: () => FocusScope.of(context).unfocus(),
                                        child: SingleChildScrollView(
                                        physics: const BouncingScrollPhysics(),
                                        padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            // ── Register ─────────────────
                                            // Single section header covering
                                            // every field below, in the
                                            // requested order: Company Name,
                                            // Username, Phone Number, Pin
                                            // Code, Password, Confirm
                                            // Password. Company Number is
                                            // kept right after Company Name
                                            // since it feeds the same signup
                                            // call (associationNumber) — drop
                                            // it if you don't need it.
                                            _sectionHeader('Register'),
                                            const SizedBox(height: 14),
                                            _glassTextField(controller: _companyNameCtrl, label: 'Company Name', icon: Icons.business_outlined),
                                            const SizedBox(height: 14),
                                            _glassTextField(controller: _usernameCtrl, label: 'Username', icon: Icons.person_outline),
                                            const SizedBox(height: 14),
                                            _glassTextField(controller: _phoneCtrl, label: 'Phone Number', icon: Icons.phone_outlined, keyType: TextInputType.phone),
                                            const SizedBox(height: 14),
                                            _glassTextField(controller: _pinCtrl, label: 'Pin Code', icon: Icons.location_on_outlined, keyType: TextInputType.number),
                                            const SizedBox(height: 14),
                                            _glassTextField(
                                              controller: _passwordCtrl,
                                              label: 'Password',
                                              icon: Icons.lock_outline,
                                              obscure: _obscurePass,
                                              onToggle: () => setState(() => _obscurePass = !_obscurePass),
                                            ),
                                            const SizedBox(height: 14),
                                            _glassTextField(
                                              controller: _confirmPassCtrl,
                                              label: 'Confirm Password',
                                              icon: Icons.lock_outline,
                                              obscure: _obscureConfirm,
                                              onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                                            ),

                                            const SizedBox(height: 28),

                                            // Terms checkbox
                                            GestureDetector(
                                              onTap: () => setState(() => _agreedToTerms = !_agreedToTerms),
                                              child: Row(
                                                children: [
                                                  AnimatedContainer(
                                                    duration: const Duration(milliseconds: 200),
                                                    width: 24,
                                                    height: 24,
                                                    decoration: BoxDecoration(
                                                      color: _agreedToTerms ? AppTheme.primaryBlue : Colors.white.withOpacity(0.1),
                                                      borderRadius: BorderRadius.circular(6),
                                                      border: Border.all(
                                                        color: _agreedToTerms ? AppTheme.primaryBlue : Colors.white.withOpacity(0.3),
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                    child: _agreedToTerms
                                                        ? const Icon(Icons.check, color: Colors.white, size: 16)
                                                        : null,
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Flexible(
                                                    child: Text.rich(
                                                      TextSpan(
                                                        text: 'I agree to the ',
                                                        style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.7)),
                                                        children: const [
                                                          TextSpan(
                                                            text: 'Terms and Conditions',
                                                            style: TextStyle(color: AppTheme.primaryBlue, fontWeight: FontWeight.w700, fontSize: 14),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),

                                            const SizedBox(height: 28),

                                            // Create account button
                                            SizedBox(
                                              width: double.infinity,
                                              height: 56,
                                              child: ElevatedButton(
                                                onPressed: (_agreedToTerms && !_isLoading)
                                                    ? _handleCreateAccount
                                                    : null,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: AppTheme.primaryBlue,
                                                  disabledBackgroundColor: AppTheme.primaryBlue.withOpacity(0.35),
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                ),
                                                child: _isLoading
                                                    ? const SizedBox(
                                                        width: 22,
                                                        height: 22,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2.4,
                                                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                        ),
                                                      )
                                                    : const Text(
                                                        'Create Account',
                                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                                                      ),
                                              ),
                                            ),
                                            const SizedBox(height: 24),

                                            // Divider
                                            Row(children: [
                                              Expanded(child: Divider(color: Colors.white.withOpacity(0.2), thickness: 1.5)),
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                                child: Text('or', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 14, fontWeight: FontWeight.w500)),
                                              ),
                                              Expanded(child: Divider(color: Colors.white.withOpacity(0.2), thickness: 1.5)),
                                            ]),
                                            const SizedBox(height: 24),

                                            // Sign In link
                                            Center(
                                              child: GestureDetector(
                                                onTap: () => Navigator.pushReplacementNamed(context, '/login'),
                                                child: RichText(
                                                  text: TextSpan(
                                                    text: 'Already have an account?  ',
                                                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 14),
                                                    children: const [
                                                      TextSpan(
                                                        text: 'Sign In',
                                                        style: TextStyle(color: AppTheme.primaryBlue, fontWeight: FontWeight.w700, fontSize: 14),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String label) => Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.8,
        ),
      );

  // Uses Material's built-in floating label (labelText) instead of a
  // static hint, so the label starts inside the field at full opacity
  // and smoothly animates up to the border the moment the user taps in
  // or starts typing. Label text and icons are now fully bright/bold
  // instead of the previous low-opacity "hint" look.
  Widget _glassTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    VoidCallback? onToggle,
    TextInputType keyType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyType,
      cursorColor: AppTheme.primaryBlue,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.black.withOpacity(0.2),
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        labelStyle: TextStyle(
          color: Colors.white.withOpacity(0.9),
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        floatingLabelStyle: const TextStyle(
          color: AppTheme.primaryBlue,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
        prefixIcon: Icon(icon, color: Colors.white, size: 22),
        suffixIcon: onToggle != null
            ? IconButton(
                icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white, size: 22),
                onPressed: onToggle,
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withOpacity(0.18), width: 1)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppTheme.primaryBlue, width: 1.8)),
      ),
    );
  }
}