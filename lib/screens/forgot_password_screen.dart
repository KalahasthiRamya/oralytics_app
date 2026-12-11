import 'package:flutter/material.dart';
import '../services/firebase_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  late AnimationController _lockController;
  late Animation<double> _lockScale;

  int _buttonState = 0; // 0 = Normal, 1 = Loading, 2 = Success
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _lockController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _lockScale = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _lockController, curve: Curves.elasticOut),
    );

    _emailFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_emailFocus.hasFocus) {
      _lockController.forward();
    } else {
      _lockController.reverse();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _emailController.dispose();
    _emailFocus.dispose();
    _lockController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() {
        _buttonState = 0;
        _isError = true;
        _statusMessage = 'Please enter a valid registered email address.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid registered email address.')),
      );
      return;
    }

    setState(() {
      _buttonState = 1;
      _statusMessage = null;
      _isError = false;
    });

    final fbRes = await FirebaseService.sendPasswordResetEmail(email);

    if (!mounted) return;

    final isSuccess = fbRes['success'] == true;
    final message = (fbRes['message'] ??
            (isSuccess
                ? 'If an account exists for that email address, Firebase has sent a password reset link. Please check your inbox and spam folder.'
                : 'Unable to send password reset email. Please try again.'))
        .toString();

    setState(() {
      _buttonState = isSuccess ? 2 : 0;
      _isError = !isSuccess;
      _statusMessage = message;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess ? Colors.green : Theme.of(context).colorScheme.error,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reset Password'),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Center(
                child: ScaleTransition(
                  scale: _lockScale,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    ),
                    child: Icon(
                      Icons.lock_reset_rounded,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Forgot Password?',
                style: theme.textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Enter your registered email address and we will send you a password reset link.',
                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: _emailFocus.hasFocus
                      ? [
                          BoxShadow(
                            color: theme.colorScheme.primary.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          )
                        ]
                      : [],
                ),
                child: TextField(
                  controller: _emailController,
                  focusNode: _emailFocus,
                  keyboardType: TextInputType.emailAddress,
                  onChanged: (_) {
                    if (_buttonState == 2 || _statusMessage != null) {
                      setState(() {
                        if (_buttonState == 2) _buttonState = 0;
                        _statusMessage = null;
                        _isError = false;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Email Address',
                    hintText: 'alex.johnson@oralytics.app',
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isError
                        ? theme.colorScheme.error.withValues(alpha: 0.08)
                        : Colors.green.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isError
                          ? theme.colorScheme.error.withValues(alpha: 0.4)
                          : Colors.green.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _isError ? Icons.error_outline : Icons.mark_email_read_outlined,
                        color: _isError ? theme.colorScheme.error : Colors.green.shade700,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(
                            color: _isError ? theme.colorScheme.error : Colors.green.shade800,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _buttonState == 1 ? null : _handleReset,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _buttonState == 2 ? Colors.green : theme.colorScheme.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 4,
                  ),
                  child: _buildButtonChild(theme),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Back to Sign In'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildButtonChild(ThemeData theme) {
    if (_buttonState == 1) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
      );
    } else if (_buttonState == 2) {
      return const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, color: Colors.white),
          SizedBox(width: 8),
          Text('Reset Link Sent!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
        ],
      );
    } else {
      return const Text(
        'Send Reset Link',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      );
    }
  }
}
