import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/user_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/country_phone_input.dart';
import '../utils/app_translations.dart';
import 'login_screen.dart';
import 'oral_health_goals_screen.dart';
import 'legal_info_screen.dart';
import 'edit_profile_screen.dart';
import 'privacy_settings_screen.dart';
import 'change_password_screen.dart';
import 'dental_profile_screen.dart';
import 'badges_screen.dart';
import 'export_data_screen.dart';
import 'subscription_screen.dart';
import 'assessment_screen.dart';
import 'oral_cancer_awareness_screen.dart';
import 'community_stories_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with TickerProviderStateMixin {
  bool _remindersEnabled = true;
  
  late AnimationController _avatarController;
  late Animation<double> _avatarScale;
  
  final int _itemCount = 16;
  late AnimationController _listController;

  @override
  void initState() {
    super.initState();
    
    _avatarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _avatarScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _avatarController, curve: Curves.elasticOut)
    );
    
    _listController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _avatarController.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _listController.forward();
    });
  }

  @override
  void dispose() {
    _avatarController.dispose();
    _listController.dispose();
    super.dispose();
  }

  Animation<Offset> _getSlideAnimation(int index) {
    final start = (index / _itemCount) * 0.5;
    final end = (start + 0.5).clamp(0.0, 1.0);
    return Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  Animation<double> _getFadeAnimation(int index) {
    final start = (index / _itemCount) * 0.5;
    final end = (start + 0.5).clamp(0.0, 1.0);
    return Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  Widget _buildAnimatedItem({required int index, required Widget child}) {
    return FadeTransition(
      opacity: _getFadeAnimation(index),
      child: SlideTransition(
        position: _getSlideAnimation(index),
        child: child,
      ),
    );
  }

  void _pickAvatarImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );

      if (pickedFile == null) {
        // User cancelled photo capture or selection gracefully
        return;
      }

      final String imagePath = pickedFile.path;

      if (!kIsWeb) {
        final file = File(imagePath);
        if (!file.existsSync() || file.lengthSync() == 0) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Invalid or unreadable image file selected.'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
      }

      if (mounted) {
        context.read<UserProvider>().setAvatarPath(imagePath);
        _avatarController.reverse().then((_) => _avatarController.forward());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.read<UserProvider>().tr('picture_updated')),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error picking avatar image ($source): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'Unable to open camera. Please ensure camera permissions are enabled in app settings.'
                  : 'Unable to access files. Please check device permissions.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showImageSourcePicker(BuildContext context) {
    final userProvider = context.read<UserProvider>();
    final bool hasAvatar = userProvider.avatarPath != null &&
        userProvider.avatarPath!.isNotEmpty &&
        (kIsWeb || File(userProvider.avatarPath!).existsSync());

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              userProvider.tr('profile_picture'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              hasAvatar
                  ? 'Update your profile picture from files or remove it.'
                  : 'Select an image file from your device or take a photo with your camera.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 24),
            if (!hasAvatar)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _pickAvatarImage(ImageSource.gallery);
                    },
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text(userProvider.tr('choose_from_files')),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _pickAvatarImage(ImageSource.camera);
                    },
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: Text(userProvider.tr('camera')),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _pickAvatarImage(ImageSource.gallery);
                    },
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text(userProvider.tr('update_picture')),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      context.read<UserProvider>().removeAvatarImage();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(userProvider.tr('picture_removed'))),
                      );
                    },
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    label: Text(userProvider.tr('remove'), style: const TextStyle(color: Colors.red)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade50,
                      side: BorderSide(color: Colors.red.shade200),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = context.watch<UserProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    
    final country = CountryPhoneInput.getCountryFromPhone(userProvider.phone);

    return Scaffold(
      appBar: AppBar(
        title: Text(userProvider.tr('my_profile')),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20.0),
          children: [
            // Profile Header
            Center(
              child: Column(
                children: [
                  ScaleTransition(
                    scale: _avatarScale,
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                          backgroundImage: (userProvider.avatarPath != null && userProvider.avatarPath!.isNotEmpty)
                              ? (kIsWeb
                                  ? NetworkImage(userProvider.avatarPath!) as ImageProvider
                                  : (File(userProvider.avatarPath!).existsSync()
                                      ? FileImage(File(userProvider.avatarPath!))
                                      : null))
                              : null,
                          child: (userProvider.avatarPath == null ||
                                  userProvider.avatarPath!.isEmpty ||
                                  (!kIsWeb && !File(userProvider.avatarPath!).existsSync()))
                              ? Icon(Icons.person, size: 60, color: theme.colorScheme.primary)
                              : null,
                        ),
                        InkWell(
                          onTap: () => _showImageSourcePicker(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: theme.colorScheme.surface, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 6,
                                )
                              ],
                            ),
                            child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(userProvider.name, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(userProvider.email, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  
                  // Profile Details Header with Country & Phone Number
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.cake, size: 16),
                        label: Text('${userProvider.age} yrs'),
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                        side: BorderSide.none,
                      ),
                      Chip(
                        avatar: const Icon(Icons.person_outline, size: 16),
                        label: Text(userProvider.gender),
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                        side: BorderSide.none,
                      ),
                      Chip(
                        avatar: Text(country.flag, style: const TextStyle(fontSize: 14)),
                        label: Text(
                          '${country.name} (${userProvider.phone.isEmpty ? "No phone" : userProvider.phone})',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                        side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Section 1: Personal & Health Settings
            _buildAnimatedItem(
              index: 0,
              child: _buildSectionHeader(userProvider.tr('personal_health'), theme),
            ),
            const SizedBox(height: 12),

            _buildAnimatedItem(
              index: 1,
              child: _buildListTile(
                icon: Icons.edit_outlined,
                title: userProvider.tr('edit_profile'),
                subtitle: userProvider.tr('edit_profile_sub'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 2,
              child: _buildListTile(
                icon: Icons.track_changes,
                title: userProvider.tr('oral_health_goals'),
                subtitle: userProvider.tr('oral_health_goals_sub'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OralHealthGoalsScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 3,
              child: _buildListTile(
                icon: Icons.medical_services_outlined,
                title: userProvider.tr('my_dental_profile'),
                subtitle: userProvider.tr('my_dental_profile_sub'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const DentalProfileScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 4,
              child: _buildListTile(
                icon: Icons.military_tech_outlined,
                title: 'Milestones & Badges',
                subtitle: 'View your earned habit recovery achievements',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BadgesScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 5,
              child: _buildListTile(
                icon: Icons.assignment_outlined,
                title: 'Retake Oral Health Assessment',
                subtitle: 'Recalculate your AI/ML oral health index & risks',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AssessmentScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 5,
              child: _buildListTile(
                icon: Icons.health_and_safety_outlined,
                title: 'Oral Cancer Self-Check Guide',
                subtitle: 'Step-by-step preventative 2-minute screening guide',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OralCancerAwarenessScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 5,
              child: _buildListTile(
                icon: Icons.groups_outlined,
                title: 'Community Stories',
                subtitle: 'Explore & share peer habit recovery milestones',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CommunityStoriesScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            const SizedBox(height: 24),

            // Section 2: App Preferences
            _buildAnimatedItem(
              index: 6,
              child: _buildSectionHeader(userProvider.tr('preferences'), theme),
            ),
            const SizedBox(height: 12),

            _buildAnimatedItem(
              index: 7,
              child: _buildListTile(
                icon: Icons.language_rounded,
                title: userProvider.tr('app_language'),
                subtitle: userProvider.selectedLanguage,
                onTap: () => _showLanguageSelectionModal(context, userProvider),
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 8,
              child: _buildSwitchTile(
                icon: Icons.dark_mode_outlined,
                title: userProvider.tr('dark_mode'),
                subtitle: userProvider.tr('dark_mode_sub'),
                value: themeProvider.isDarkMode,
                onChanged: (val) {
                  themeProvider.toggleTheme(val);
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 9,
              child: _buildSwitchTile(
                icon: Icons.notifications_outlined,
                title: userProvider.tr('reminders'),
                subtitle: userProvider.tr('reminders_sub'),
                value: _remindersEnabled,
                onChanged: (val) {
                  setState(() => _remindersEnabled = val);
                },
                theme: theme,
              ),
            ),

            const SizedBox(height: 24),

            // Section 3: Data & Security
            _buildAnimatedItem(
              index: 10,
              child: _buildSectionHeader(userProvider.tr('data_privacy'), theme),
            ),
            const SizedBox(height: 12),

            _buildAnimatedItem(
              index: 11,
              child: _buildListTile(
                icon: Icons.security_outlined,
                title: userProvider.tr('privacy_controls'),
                subtitle: userProvider.tr('privacy_controls_sub'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrivacySettingsScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 12,
              child: _buildListTile(
                icon: Icons.lock_outline,
                title: userProvider.tr('change_password'),
                subtitle: userProvider.tr('change_password_sub'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 13,
              child: _buildListTile(
                icon: Icons.download_rounded,
                title: 'Export Health Records',
                subtitle: 'Export clinical data as JSON or summary file',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ExportDataScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 14,
              child: _buildListTile(
                icon: Icons.verified_user_outlined,
                title: '100% Free Access Guarantee',
                subtitle: 'Zero paywalls, zero subscriptions, forever free',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            _buildAnimatedItem(
              index: 14,
              child: _buildListTile(
                icon: Icons.info_outline,
                title: userProvider.tr('terms_service'),
                subtitle: userProvider.tr('terms_service_sub'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LegalInfoScreen()),
                  );
                },
                theme: theme,
              ),
            ),

            const SizedBox(height: 32),

            // Logout & Delete Account Action Buttons
            _buildAnimatedItem(
              index: 15,
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _showLogoutConfirmation,
                      icon: const Icon(Icons.logout, color: Colors.red),
                      label: Text(
                        userProvider.tr('sign_out'),
                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const PrivacySettingsScreen()),
                        );
                      },
                      icon: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
                      label: Text(
                        'Delete Account',
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 4.0),
      child: Text(
        title,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required ThemeData theme,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: theme.colorScheme.primary),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required ThemeData theme,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: theme.colorScheme.primary),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          trailing: Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: theme.colorScheme.primary,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  void _showLanguageSelectionModal(BuildContext context, UserProvider userProvider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                userProvider.tr('select_language'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                userProvider.tr('choose_language_desc'),
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  children: AppTranslations.supportedLanguages.map((lang) {
                    final isSelected = userProvider.selectedLanguage == lang['name'];
                    return ListTile(
                      leading: Text(lang['flag']!, style: const TextStyle(fontSize: 24)),
                      title: Text(lang['name']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(lang['native']!),
                      trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: Color(0xFF14B8A6)) : null,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () async {
                        await userProvider.setLanguage(lang['name']!);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Language updated to ${lang['name']}'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutConfirmation() {
    final userProvider = context.read<UserProvider>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(userProvider.tr('sign_out')),
        content: const Text('Are you sure you want to sign out of Oralytics?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(userProvider.tr('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<UserProvider>().setLoggedIn(false);
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            child: Text(userProvider.tr('sign_out'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
