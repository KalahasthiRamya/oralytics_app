import 'package:flutter/material.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  
  final FocusNode _currentFocus = FocusNode();
  final FocusNode _newFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  int _buttonState = 0; // 0 = Normal, 1 = Loading, 2 = Success
  bool _startAnimations = false;

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _cleanLegacyStoredPassword();
    
    _currentFocus.addListener(_onFocusChange);
    _newFocus.addListener(_onFocusChange);
    _confirmFocus.addListener(_onFocusChange);
    
    _newPasswordController.addListener(_onPasswordChange);

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => _startAnimations = true);
    });
  }

  Future<void> _cleanLegacyStoredPassword() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey('user_password')) {
        await prefs.remove('user_password');
      }
    } catch (_) {}
  }

  void _onFocusChange() {
    setState(() {}); // Trigger rebuild for AnimatedContainers
  }
  
  void _onPasswordChange() {
    setState(() {}); // Trigger rebuild for Password Strength Meter
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _currentFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _updatePassword() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _buttonState = 1); // Loading
      
      final currentPassword = _currentPasswordController.text;
      final newPassword = _newPasswordController.text;
      final confirmPassword = _confirmPasswordController.text;

      // Safely purge legacy plaintext password storage key
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('user_password');
      } catch (_) {}

      final res = await ApiService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        setState(() => _buttonState = 2); // Success
        await Future.delayed(const Duration(milliseconds: 1000));
        
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'Password updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        setState(() => _buttonState = 0); // Reset to allow retry
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? 'Failed to update password. Please check your current password.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  // Password Strength Logic
  double _getPasswordStrength() {
    String p = _newPasswordController.text;
    if (p.isEmpty) return 0.0;
    double strength = 0.0;
    if (p.length >= 6) strength += 0.33;
    if (p.length >= 10) strength += 0.33;
    if (p.contains(RegExp(r'[A-Z]'))) strength += 0.17;
    if (p.contains(RegExp(r'[0-9!@#$%^&*(),.?":{}|<>]'))) strength += 0.17;
    return strength.clamp(0.0, 1.0);
  }

  Color _getStrengthColor(double strength) {
    if (strength == 0) return Colors.transparent;
    if (strength < 0.4) return Colors.red;
    if (strength < 0.8) return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strength = _getPasswordStrength();
    final strengthColor = _getStrengthColor(strength);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Change Password'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedOpacity(
                opacity: _startAnimations ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 600),
                child: Text('Update Password', style: theme.textTheme.headlineMedium),
              ),
              const SizedBox(height: 8),
              AnimatedOpacity(
                opacity: _startAnimations ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 800),
                child: Text('Ensure your account stays secure.', style: theme.textTheme.bodyMedium),
              ),
              const SizedBox(height: 32),
              
              _buildAnimatedInput(
                theme,
                'Current Password',
                Icons.lock_outline,
                _currentFocus,
                _currentPasswordController,
                0,
                _obscureCurrent,
                () => setState(() => _obscureCurrent = !_obscureCurrent),
                (value) {
                  if (value == null || value.isEmpty) return 'Please enter your current password';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              _buildAnimatedInput(
                theme,
                'New Password',
                Icons.lock,
                _newFocus,
                _newPasswordController,
                1,
                _obscureNew,
                () => setState(() => _obscureNew = !_obscureNew),
                (value) {
                  if (value == null || value.length < 6) return 'Password must be at least 6 characters';
                  return null;
                },
              ),
              
              // Dynamic Password Strength Meter
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    children: [
                      Container(
                        height: 6,
                        width: constraints.maxWidth,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        height: 6,
                        width: constraints.maxWidth * strength,
                        decoration: BoxDecoration(
                          color: strengthColor,
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: [
                            if (strength > 0)
                              BoxShadow(
                                color: strengthColor.withOpacity(0.5),
                                blurRadius: 6,
                                spreadRadius: 1,
                              )
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              
              _buildAnimatedInput(
                theme,
                'Confirm New Password',
                Icons.lock,
                _confirmFocus,
                _confirmPasswordController,
                2,
                _obscureConfirm,
                () => setState(() => _obscureConfirm = !_obscureConfirm),
                (value) {
                  if (value != _newPasswordController.text) return 'Passwords do not match';
                  return null;
                },
              ),
              const SizedBox(height: 48),
              
              // Success Sequence Action Button
              Center(
                child: GestureDetector(
                  onTap: _buttonState == 0 ? _updatePassword : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOutBack,
                    height: 56,
                    width: _buttonState == 0 ? double.infinity : 56,
                    decoration: BoxDecoration(
                      color: _buttonState == 2 ? Colors.green : theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(_buttonState == 0 ? 16 : 28),
                      boxShadow: [
                        BoxShadow(
                          color: (_buttonState == 2 ? Colors.green : theme.colorScheme.primary).withOpacity(0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (child, animation) => ScaleTransition(
                          scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                          child: child,
                        ),
                        child: _getButtonContent(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedInput(
    ThemeData theme,
    String label,
    IconData icon,
    FocusNode focusNode,
    TextEditingController controller,
    int index,
    bool obscureText,
    VoidCallback onToggleVisibility,
    String? Function(String?) validator,
  ) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: _startAnimations ? 1.0 : 0.0),
      duration: Duration(milliseconds: 600 + (index * 200)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (focusNode.hasFocus)
              BoxShadow(color: theme.colorScheme.primary.withOpacity(0.2), blurRadius: 12, spreadRadius: 2),
          ],
        ),
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          obscureText: obscureText,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon),
            suffixIcon: IconButton(
              icon: Icon(
                obscureText ? Icons.visibility_off : Icons.visibility,
                color: theme.colorScheme.primary,
              ),
              onPressed: onToggleVisibility,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            filled: true,
            fillColor: theme.colorScheme.surface,
          ),
          validator: validator,
        ),
      ),
    );
  }

  Widget _getButtonContent() {
    switch (_buttonState) {
      case 1:
        return const SizedBox(
          key: ValueKey<int>(1),
          width: 24,
          height: 24,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
        );
      case 2:
        return const Icon(
          Icons.check,
          key: ValueKey<int>(2),
          color: Colors.white,
          size: 32,
        );
      default:
        return const Text(
          'Update Password',
          key: ValueKey<int>(0),
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        );
    }
  }
}
