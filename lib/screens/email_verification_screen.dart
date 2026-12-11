import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import 'assessment_screen.dart';
import 'login_screen.dart';
import 'main_navigation.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final bool isSignup;
  final bool initialEmailSent;
  final String? pendingName;
  final String? pendingPhone;
  final String? pendingAge;
  final String? pendingGender;

  const EmailVerificationScreen({
    super.key,
    required this.email,
    required this.isSignup,
    this.initialEmailSent = false,
    this.pendingName,
    this.pendingPhone,
    this.pendingAge,
    this.pendingGender,
  });

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  bool _isChecking = false;
  bool _isResending = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmailSent) {
      _statusMessage =
          'A verification email has been sent to ${widget.email}. Click the link in your inbox, then tap "I\'ve Verified — Continue".';
      _isError = false;
    } else {
      _statusMessage =
          'Email verification is required before accessing Oralytics. Tap "Resend Verification Email" if needed, verify via the link, and then tap "I\'ve Verified — Continue".';
      _isError = false;
    }
  }

  Future<void> _handleCheckAndContinue() async {
    setState(() {
      _isChecking = true;
      _statusMessage = null;
      _isError = false;
    });

    final userProvider = context.read<UserProvider>();
    final res = await userProvider.completeEmailVerification(
      isSignup: widget.isSignup,
      name: widget.pendingName,
      phone: widget.pendingPhone,
      age: widget.pendingAge,
      gender: widget.pendingGender,
    );

    if (!mounted) return;
    setState(() => _isChecking = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email verified! Signing you in...'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => widget.isSignup ? const AssessmentScreen() : const MainNavigation(),
        ),
        (route) => false,
      );
    } else {
      final msg = (res['message'] ?? 'Email verification is still required.').toString();
      setState(() {
        _statusMessage = msg;
        _isError = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _handleResendEmail() async {
    setState(() => _isResending = true);
    final res = await context.read<UserProvider>().resendVerificationEmail();
    if (!mounted) return;
    setState(() {
      _isResending = false;
      _statusMessage = (res['message'] ?? 'Unable to send verification email.').toString();
      _isError = res['success'] != true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_statusMessage!),
        backgroundColor: res['success'] == true
            ? Colors.green
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _handleBackToSignIn() async {
    await context.read<UserProvider>().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => LoginScreen(prefilledEmail: widget.email)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Your Email'),
        automaticallyImplyLeading: false,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      ),
                      child: Icon(
                        Icons.mark_email_unread_outlined,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Email Verification Required',
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'To protect your account and health data, please verify ${widget.email} before accessing Oralytics.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey.shade600, height: 1.45),
                    textAlign: TextAlign.center,
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _isError
                            ? theme.colorScheme.error.withValues(alpha: 0.08)
                            : theme.colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _isError
                              ? theme.colorScheme.error.withValues(alpha: 0.4)
                              : theme.colorScheme.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          color: _isError ? theme.colorScheme.error : theme.colorScheme.onSurface,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: _isChecking ? null : _handleCheckAndContinue,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: _isChecking
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                            )
                          : const Icon(Icons.verified_user_outlined),
                      label: Text(
                        _isChecking ? 'Checking Verification...' : 'I\'ve Verified — Continue',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _isResending ? null : _handleResendEmail,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: _isResending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.forward_to_inbox_outlined),
                    label: Text(_isResending ? 'Sending...' : 'Resend Verification Email'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _handleBackToSignIn,
                    child: const Text('Back to Sign In'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
