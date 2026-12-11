import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/user_provider.dart';
import '../widgets/country_phone_input.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @visibleForTesting
  static bool? debugIsWebOverride;

  static bool get _isWeb => debugIsWebOverride ?? kIsWeb;

  /// Resolves a local avatar [File] on non-Web platforms without invoking
  /// `dart:io` filesystem checks on Web or for empty paths.
  @visibleForTesting
  static File? resolveInitialAvatarFile(String? avatarPath, {bool? isWeb}) {
    final effectiveIsWeb = isWeb ?? _isWeb;
    if (effectiveIsWeb || avatarPath == null || avatarPath.isEmpty) {
      return null;
    }
    final file = File(avatarPath);
    return file.existsSync() ? file : null;
  }

  static const List<String> genderOptions = [
    'Male',
    'Female',
    'Non-binary',
    'Other',
    'Prefer not to say',
  ];

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _ageController;
  String? _selectedGender;
  File? _avatarImage;

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _ageFocus = FocusNode();

  bool _startAnimations = false;
  int _saveState = 0; // 0 = Normal, 1 = Loading, 2 = Success
  
  late AnimationController _avatarController;
  late Animation<double> _avatarScale;

  @override
  void initState() {
    super.initState();
    final user = context.read<UserProvider>();
    _nameController = TextEditingController(text: user.name);
    _emailController = TextEditingController(text: user.email);
    _phoneController = TextEditingController(text: user.phone);
    _ageController = TextEditingController(text: user.age);
    
    _avatarImage = EditProfileScreen.resolveInitialAvatarFile(user.avatarPath);

    // Safely check if user.gender is in the valid items list
    _selectedGender = EditProfileScreen.genderOptions.contains(user.gender) 
        ? user.gender 
        : EditProfileScreen.genderOptions[2]; // Default to 'Non-binary'

    _nameFocus.addListener(_onFocusChange);
    _emailFocus.addListener(_onFocusChange);
    _phoneFocus.addListener(_onFocusChange);
    _ageFocus.addListener(_onFocusChange);

    _avatarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _avatarScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _avatarController, curve: Curves.elasticOut)
    );

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() => _startAnimations = true);
        _avatarController.forward();
      }
    });
  }

  void _onFocusChange() {
    setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _ageFocus.dispose();
    _avatarController.dispose();
    super.dispose();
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
        // User cancelled picker gracefully
        return;
      }

      final String imagePath = pickedFile.path;

      if (!EditProfileScreen._isWeb) {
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
        setState(() {
          if (!EditProfileScreen._isWeb) {
            _avatarImage = File(imagePath);
          }
        });
        context.read<UserProvider>().setAvatarPath(imagePath);
        _avatarController.reverse().then((_) => _avatarController.forward());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile picture updated successfully!'),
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

  void _showImageSourcePicker() {
    final userProvider = context.read<UserProvider>();
    final bool isWeb = EditProfileScreen._isWeb;
    final bool hasAvatar =
        (!isWeb && _avatarImage != null && _avatarImage!.existsSync()) ||
        (userProvider.avatarPath != null &&
            userProvider.avatarPath!.isNotEmpty &&
            (isWeb || File(userProvider.avatarPath!).existsSync()));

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
                      setState(() {
                        _avatarImage = null;
                      });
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

  void _saveProfile() async {
    if (_formKey.currentState!.validate() && _saveState == 0) {
      setState(() => _saveState = 1); // Loading
      
      final userProvider = context.read<UserProvider>();
      final success = await userProvider.updateProfile(
        _nameController.text.trim(),
        userProvider.email,
        _phoneController.text.trim(),
        _ageController.text.trim(),
        _selectedGender ?? 'Other',
      );

      if (mounted) {
        if (success) {
          setState(() => _saveState = 2); // Success
          await Future.delayed(const Duration(milliseconds: 400));
          if (mounted) {
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile updated and saved permanently!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          setState(() => _saveState = 0);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                userProvider.lastProfileUpdateError ??
                    'Unable to save your changes. Please try again.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = context.watch<UserProvider>();
    final bool isWeb = EditProfileScreen._isWeb;
    final bool hasAvatar =
        (!isWeb && _avatarImage != null && _avatarImage!.existsSync()) ||
        (userProvider.avatarPath != null &&
            userProvider.avatarPath!.isNotEmpty &&
            (isWeb || File(userProvider.avatarPath!).existsSync()));

    ImageProvider? avatarImageProvider;
    if (userProvider.avatarPath != null && userProvider.avatarPath!.isNotEmpty) {
      if (isWeb) {
        avatarImageProvider = NetworkImage(userProvider.avatarPath!);
      } else if (File(userProvider.avatarPath!).existsSync()) {
        avatarImageProvider = FileImage(File(userProvider.avatarPath!));
      } else if (_avatarImage != null && _avatarImage!.existsSync()) {
        avatarImageProvider = FileImage(_avatarImage!);
      }
    } else if (!isWeb && _avatarImage != null && _avatarImage!.existsSync()) {
      avatarImageProvider = FileImage(_avatarImage!);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Profile Avatar with Edit/Remove Badge
                ScaleTransition(
                  scale: _avatarScale,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 56,
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                        backgroundImage: avatarImageProvider,
                        onBackgroundImageError: avatarImageProvider != null ? (_, _) {} : null,
                        child: !hasAvatar
                            ? Icon(Icons.person, size: 64, color: theme.colorScheme.primary)
                            : null,
                      ),
                      InkWell(
                        onTap: _showImageSourcePicker,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.all(8),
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
                          child: const Icon(Icons.camera_alt, size: 20, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                TextButton.icon(
                  onPressed: _showImageSourcePicker,
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Change or Remove Photo'),
                ),

                const SizedBox(height: 24),

                // Full Name
                AnimatedOpacity(
                  opacity: _startAnimations ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 400),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: _nameFocus.hasFocus
                          ? [BoxShadow(color: theme.colorScheme.primary.withValues(alpha: 0.25), blurRadius: 8)]
                          : [],
                    ),
                    child: TextFormField(
                      controller: _nameController,
                      focusNode: _nameFocus,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: const Icon(Icons.person_outline),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Please enter your name';
                        return null;
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Email Address
                AnimatedOpacity(
                  opacity: _startAnimations ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 500),
                  child: TextFormField(
                    controller: _emailController,
                    focusNode: _emailFocus,
                    readOnly: true,
                    mouseCursor: SystemMouseCursors.forbidden,
                    enableInteractiveSelection: true,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      helperText:
                          'Managed through verified Firebase Authentication and cannot be changed here.',
                      helperMaxLines: 2,
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                      prefixIcon: Icon(Icons.email_outlined, color: theme.colorScheme.onSurfaceVariant),
                      suffixIcon: Icon(Icons.lock_outline, size: 18, color: theme.colorScheme.onSurfaceVariant),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.4)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.4)),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Please enter your email';
                      if (!val.contains('@')) return 'Enter a valid email address';
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 18),

                // Phone Input Widget with Country Selector
                AnimatedOpacity(
                  opacity: _startAnimations ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 600),
                  child: CountryPhoneInput(
                    controller: _phoneController,
                    focusNode: _phoneFocus,
                  ),
                ),
                const SizedBox(height: 18),

                // Age & Gender Row
                AnimatedOpacity(
                  opacity: _startAnimations ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 700),
                  child: Row(
                    children: [
                      // Age
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: _ageFocus.hasFocus
                                ? [BoxShadow(color: theme.colorScheme.primary.withValues(alpha: 0.25), blurRadius: 8)]
                                : [],
                          ),
                          child: TextFormField(
                            controller: _ageController,
                            focusNode: _ageFocus,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Age',
                              prefixIcon: const Icon(Icons.cake_outlined),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Enter age';
                              final ageNum = int.tryParse(val.trim());
                              if (ageNum == null || ageNum < 1 || ageNum > 120) return 'Invalid age';
                              return null;
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Gender Dropdown
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedGender,
                          decoration: InputDecoration(
                            labelText: 'Gender',
                            prefixIcon: const Icon(Icons.people_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          items: EditProfileScreen.genderOptions.map((g) {
                            return DropdownMenuItem(value: g, child: Text(g));
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedGender = val),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Save Profile Button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _saveState != 0 ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 4,
                    ),
                    child: _saveState == 1
                        ? const CircularProgressIndicator(color: Colors.white)
                        : _saveState == 2
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle_outline, color: Colors.white),
                                  SizedBox(width: 8),
                                  Text('Saved Successfully!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                ],
                              )
                            : const Text('Save Profile Changes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
