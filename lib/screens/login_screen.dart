import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../services/firebase_service.dart';
import '../widgets/country_phone_input.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/responsive_card.dart';
import 'signup_screen.dart';
import 'forgot_password_screen.dart';
import 'main_navigation.dart';

class LoginScreen extends StatefulWidget {
  final String? prefilledEmail;
  final String? prefilledPhone;
  const LoginScreen({super.key, this.prefilledEmail, this.prefilledPhone});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  final _passwordController = TextEditingController();

  final _emailFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _isPhoneLogin = true;
  bool _obscureText = true;
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _logoScale;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.prefilledEmail ?? '');
    _phoneController = TextEditingController(text: widget.prefilledPhone ?? '');

    if (widget.prefilledEmail != null &&
        widget.prefilledEmail!.isNotEmpty &&
        (widget.prefilledPhone == null || widget.prefilledPhone!.isEmpty)) {
      _isPhoneLogin = false;
    } else {
      _isPhoneLogin = true;
    }

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _logoScale = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _emailFocus.addListener(_onFocusChange);
    _phoneFocus.addListener(_onFocusChange);
    _passwordFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _animationController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      final userProvider = context.read<UserProvider>();
      final identifier = _isPhoneLogin ? _phoneController.text : _emailController.text;

      final result = await userProvider.loginWithCredentials(
        identifier,
        _passwordController.text,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (result['success'] == true) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
      } else {
        final statusCode = result['statusCode'];
        final message = result['message'] ?? 'Authentication failed.';

        if (statusCode == 404) {
          _showAccountNotFoundDialog(message);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Theme.of(context).colorScheme.error,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  void _showAccountNotFoundDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(Icons.account_circle_outlined, size: 56, color: Colors.orange),
        title: const Text('Account Not Found'),
        content: Text(
          '$message\n\nWould you like to create a new account now?',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Try Again'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SignupScreen(
                    prefilledEmail: _emailController.text,
                    prefilledPhone: _phoneController.text,
                  ),
                ),
              );
            },
            child: const Text('Create Account'),
          ),
        ],
      ),
    );
  }

  void _showGoogleAccountPicker() {
    _showOAuthUnavailableDialog('Google');
  }

  void _showMicrosoftAccountPicker() {
    _showOAuthUnavailableDialog('Microsoft');
  }

  void _showOAuthUnavailableDialog(String provider) {
    final isMicrosoft = provider == 'Microsoft';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(
              provider == 'Google' ? Icons.g_mobiledata : Icons.window,
              color: provider == 'Google' ? const Color(0xFF4285F4) : const Color(0xFF00A4EF),
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('$provider Sign-In'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isMicrosoft
                  ? 'Microsoft Sign-In is currently unavailable because Microsoft Entra ID application integration is not configured on this system.'
                  : 'OAuth 2.0 Single Sign-On requires registered client credentials (OAuth Client ID) in the $provider developer console.',
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.security_rounded, color: Colors.blue, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'To protect your health records and prevent unauthorized account access, unverified claims are blocked. Please sign in with verified Email & Password or SMS Phone OTP.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _isPhoneLogin = false);
            },
            child: const Text('Use Email & Password'),
          ),
        ],
      ),
    );
  }

  void _sendRealPhoneVerificationCode() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid phone number.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sending SMS OTP code...'), duration: Duration(seconds: 2)),
    );

    await FirebaseService.sendPhoneVerificationCode(
      phoneNumber: phone,
      onCodeSent: (verificationId, resendToken) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📱 SMS OTP Verification Code sent to $phone'),
            backgroundColor: const Color(0xFF14B8A6),
            duration: const Duration(seconds: 4),
          ),
        );
        _openSmsCodeVerificationSheet(verificationId, phone);
      },
      onError: (errorMessage) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📱 SMS Verification Failed: $errorMessage'),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: const Duration(seconds: 6),
          ),
        );
      },
      onAutoVerified: (credential) async {
        if (!mounted) return;
        setState(() => _isLoading = false);
        String? idToken;
        try {
          final userCred = await FirebaseService.auth.signInWithCredential(credential);
          idToken = await userCred.user?.getIdToken();
        } catch (_) {}
        if (!mounted) return;
        final res = await context.read<UserProvider>().loginWithPhoneOtp(
          phone: phone,
          idToken: idToken,
        );
        if (res['success'] == true && mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const MainNavigation()),
            (route) => false,
          );
        }
      },
    );
  }

  void _openSmsCodeVerificationSheet(String verificationId, String phone) {
    final controllers = List.generate(6, (_) => TextEditingController());
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 24, right: 24, top: 28, bottom: MediaQuery.of(ctx).viewInsets.bottom + 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Icon(Icons.sms_outlined, color: Color(0xFF14B8A6), size: 48),
            const SizedBox(height: 12),
            Text('Enter 6-Digit SMS OTP Code', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Sent via SMS to $phone', style: TextStyle(color: Colors.grey.shade700), textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(6, (i) => SizedBox(
                width: 44,
                child: TextField(
                  controller: controllers[i],
                  autofocus: i == 0,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  maxLength: 1,
                  decoration: InputDecoration(
                    hintText: '${i + 1}',
                    counterText: '',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (val) {
                    if (val.isNotEmpty && i < 5) FocusScope.of(ctx).nextFocus();
                  },
                ),
              )),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () async {
                  final smsCode = controllers.map((c) => c.text).join();
                  if (smsCode.length < 6) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter all 6 digits of the OTP code.')),
                    );
                    return;
                  }

                  Navigator.pop(ctx);

                  final verifyResult = await FirebaseService.verifySmsCode(
                    verificationId: verificationId,
                    smsCode: smsCode,
                  );

                  if (!mounted) return;

                  if (verifyResult['success'] == true) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✅ Phone SMS verification successful!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                    final userProv = context.read<UserProvider>();
                    String? idToken;
                    try {
                      final cred = verifyResult['userCredential'];
                      if (cred != null) {
                        idToken = await cred.user?.getIdToken();
                      }
                    } catch (_) {}
                    final res = await userProv.loginWithPhoneOtp(
                      phone: phone,
                      idToken: idToken,
                      otp: smsCode,
                    );
                    if (res['success'] == true && mounted) {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const MainNavigation()),
                        (route) => false,
                      );
                    }
                  } else {
                    final msg = verifyResult['message'] ?? 'SMS OTP Verification Failed.';
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('⚠️ $msg'),
                        backgroundColor: Theme.of(context).colorScheme.error,
                        duration: const Duration(seconds: 4),
                      ),
                    );
                  }
                },
                child: const Text('Verify & Sign In'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveLayout.isDesktop(context);
    final isTablet = ResponsiveLayout.isTablet(context);

    return Scaffold(
      body: Row(
        children: [
          if (isDesktop || isTablet)
            Expanded(
              flex: 5,
              child: _buildBrandingSidePanel(context),
            ),
          Expanded(
            flex: (isDesktop || isTablet) ? 6 : 1,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 24.0),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: ResponsiveCard(
                    padding: const EdgeInsets.all(32.0),
                    child: _buildLoginForm(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandingSidePanel(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            primaryColor,
            const Color(0xFF0F766E),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(48.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.clean_hands_rounded, color: Colors.white, size: 36),
              ),
              const SizedBox(width: 16),
              const Text(
                'Oralytics',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          const Text(
            'Preventive Dental Health & Recovery Platform',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'AI-powered clinical guidance, habit tracking, oral risk assessment, and recovery analytics designed for long-term health.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 16,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 40),
          _buildFeatureBadge(Icons.auto_awesome_rounded, 'AI Clinical Dental Assistant'),
          const SizedBox(height: 14),
          _buildFeatureBadge(Icons.bar_chart_rounded, 'Interactive Tooth & Risk Analytics'),
          const SizedBox(height: 14),
          _buildFeatureBadge(Icons.shield_rounded, '100% Free & Secure Data Protection'),
        ],
      ),
    );
  }

  Widget _buildFeatureBadge(IconData icon, String text) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScaleTransition(
            scale: _logoScale,
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [theme.colorScheme.primary, theme.colorScheme.secondary],
                ),
              ),
              child: const Icon(Icons.clean_hands, size: 36, color: Colors.white),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Welcome Back',
            style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Sign in to access your Oral Health Dashboard',
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Container(
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _isPhoneLogin = true),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isPhoneLogin ? theme.colorScheme.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.phone_iphone, size: 18, color: _isPhoneLogin ? theme.colorScheme.primary : Colors.grey),
                            const SizedBox(width: 6),
                            Text('Phone / OTP', style: TextStyle(fontWeight: _isPhoneLogin ? FontWeight.bold : FontWeight.normal)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _isPhoneLogin = false),
                    child: Container(
                      decoration: BoxDecoration(
                        color: !_isPhoneLogin ? theme.colorScheme.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.email_outlined, size: 18, color: !_isPhoneLogin ? theme.colorScheme.primary : Colors.grey),
                            const SizedBox(width: 6),
                            Text('Email', style: TextStyle(fontWeight: !_isPhoneLogin ? FontWeight.bold : FontWeight.normal)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_isPhoneLogin) ...[
            CountryPhoneInput(
              controller: _phoneController,
              focusNode: _phoneFocus,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _sendRealPhoneVerificationCode,
              icon: const Icon(Icons.phonelink_ring),
              label: const Text('Send 6-Digit SMS Code'),
            ),
          ] else ...[
            TextFormField(
              controller: _emailController,
              focusNode: _emailFocus,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email Address',
                hintText: 'alex.johnson@oralytics.app',
                prefixIcon: const Icon(Icons.email_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return 'Please enter your email';
                if (!value.contains('@')) return 'Enter a valid email address';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              focusNode: _passwordFocus,
              obscureText: _obscureText,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscureText ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _obscureText = !_obscureText),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please enter your password';
                return null;
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                  );
                },
                child: const Text('Forgot Password?'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleLogin,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Sign In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              side: BorderSide(color: theme.colorScheme.primary),
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SignupScreen(
                    prefilledEmail: _emailController.text,
                    prefilledPhone: _phoneController.text,
                  ),
                ),
              );
            },
            child: Text(
              'Don\'t have an account? Sign Up',
              style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: Text('OR SOCIAL LOGIN', style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey)),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showGoogleAccountPicker,
                  icon: const Icon(Icons.g_mobiledata, color: Color(0xFF4285F4), size: 24),
                  label: const Text('Google'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showMicrosoftAccountPicker,
                  icon: const Icon(Icons.window, color: Color(0xFF00A4EF), size: 20),
                  label: const Text('Microsoft'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
