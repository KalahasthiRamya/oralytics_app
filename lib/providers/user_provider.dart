import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/firebase_service.dart';
import '../utils/app_translations.dart';

class UserProvider with ChangeNotifier {
  final SharedPreferences prefs;
  
  String _name = 'Alex Johnson';
  String _email = 'alex.johnson@oralytics.app';
  String _phone = '+1 (555) 234-5678';
  String _age = '28';
  String _gender = 'Non-binary';
  String _uid = '';
  String? _avatarPath;
  Map<String, dynamic> _dentalProfile = {};
  Map<String, bool> _privacySettings = {
    'shareDataWithDentist': true,
    'anonymousAnalytics': true,
    'publicRecoveryStories': false,
  };
  
  // Auth State
  bool _isLoggedIn = false;
  
  // Goals
  bool _wantsToWhitenTeeth = false;
  bool _wantsToReduceBleeding = true;
  String _selectedLanguage = 'English';

  String get selectedLanguage => _selectedLanguage;
  String tr(String key) => AppTranslations.getText(_selectedLanguage, key);

  UserProvider(this.prefs) {
    _invalidateLegacyDummySessions();
    _isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    if (FirebaseService.isInitialized &&
        FirebaseService.hasActiveAuthUser &&
        !FirebaseService.isCurrentUserEmailVerified) {
      _isLoggedIn = false;
      prefs.setBool('isLoggedIn', false);
      prefs.remove('access_token');
      prefs.remove('refresh_token');
    }
    _wantsToWhitenTeeth = prefs.getBool('wantsToWhitenTeeth') ?? false;
    _wantsToReduceBleeding = prefs.getBool('wantsToReduceBleeding') ?? true;
    _selectedLanguage = prefs.getString('user_language') ?? 'English';
    
    _name = prefs.getString('user_name') ?? 'Alex Johnson';
    _email = prefs.getString('user_email') ?? 'alex.johnson@oralytics.app';
    _phone = prefs.getString('user_phone') ?? '+1 (555) 234-5678';
    _age = prefs.getString('user_age') ?? '28';
    _gender = prefs.getString('user_gender') ?? 'Non-binary';
    _uid = prefs.getString('user_uid') ?? '';
    _avatarPath = prefs.getString('user_avatar_path');
    

    if (_isLoggedIn) {
      fetchProfile();
    }
  }

  void _invalidateLegacyDummySessions() {
    final token = prefs.getString('access_token');
    if (token == 'offline_session_token' || token == 'offline_phone_token') {
      prefs.remove('access_token');
      prefs.remove('refresh_token');
      prefs.setBool('isLoggedIn', false);
      _isLoggedIn = false;
    }
  }

  Future<void> setLanguage(String lang) async {
    _selectedLanguage = lang;
    await prefs.setString('user_language', lang);
    notifyListeners();
  }
  
  // 100% Free Plan Getters (All features unlocked)
  bool get isTrialActive => false;
  bool get isTrialExpired => false;
  bool get isSubscribed => true;
  String get subscriptionPlanName => '100% Free Unlocked';
  
  Future<void> fetchProfile() async {
    try {
      final res = await ApiService.getProfile();
      if (res['success'] == true && res['data'] != null) {
        final serverData = res['data'];
        if (serverData['name'] != null && serverData['name'].toString().isNotEmpty) {
          _name = serverData['name'];
        }
        if (serverData['email'] != null && serverData['email'].toString().isNotEmpty) {
          _email = serverData['email'];
        }
        if (serverData['phone'] != null && serverData['phone'].toString().isNotEmpty) {
          _phone = serverData['phone'];
        }
        if (serverData['age'] != null && serverData['age'].toString().isNotEmpty) {
          _age = serverData['age'];
        }
        if (serverData['gender'] != null && serverData['gender'].toString().isNotEmpty) {
          _gender = serverData['gender'];
        }
        if (serverData['id'] != null || serverData['_id'] != null) {
          _uid = (serverData['id'] ?? serverData['_id']).toString();
        }
        if (serverData['dentalProfile'] is Map) {
          _dentalProfile = Map<String, dynamic>.from(serverData['dentalProfile'] as Map);
        }
        if (serverData['privacySettings'] is Map) {
          final ps = serverData['privacySettings'] as Map;
          _privacySettings = {
            'shareDataWithDentist': ps['shareDataWithDentist'] is bool ? ps['shareDataWithDentist'] as bool : true,
            'anonymousAnalytics': ps['anonymousAnalytics'] is bool ? ps['anonymousAnalytics'] as bool : true,
            'publicRecoveryStories': ps['publicRecoveryStories'] is bool ? ps['publicRecoveryStories'] as bool : false,
          };
        }
        _saveLocalProfile();
        _syncToFirebase();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Error fetching profile: $e");
    }
  }

  void _saveLocalProfile() {
    prefs.setString('user_name', _name);
    prefs.setString('user_email', _email);
    prefs.setString('user_phone', _phone);
    prefs.setString('user_age', _age);
    prefs.setString('user_gender', _gender);
    if (_uid.isNotEmpty) prefs.setString('user_uid', _uid);
    if (_avatarPath != null) {
      prefs.setString('user_avatar_path', _avatarPath!);
    } else {
      prefs.remove('user_avatar_path');
    }
  }

  void _clearLocalProfile() {
    prefs.remove('user_name');
    prefs.remove('user_email');
    prefs.remove('user_phone');
    prefs.remove('user_age');
    prefs.remove('user_gender');
    prefs.remove('user_uid');
    prefs.remove('user_avatar_path');
    prefs.remove('access_token');
    prefs.remove('refresh_token');
    
    _name = 'New User';
    _email = 'user@oralytics.app';
    _phone = '';
    _age = '25';
    _gender = 'Other';
    _uid = '';
    _avatarPath = null;
    _dentalProfile = {};
    _privacySettings = {
      'shareDataWithDentist': true,
      'anonymousAnalytics': true,
      'publicRecoveryStories': false,
    };
  }

  void _syncToFirebase() {
    if (_uid.isEmpty) {
      _uid = _email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    }
    FirebaseService.syncUserProfile(
      uid: _uid,
      name: _name,
      email: _email,
      phone: _phone,
      age: _age,
      gender: _gender,
    );
  }

  String get name => _name;
  String get email => _email;
  String get phone => _phone;
  String get age => _age;
  String get gender => _gender;
  String get uid => _uid;
  String? get avatarPath => _avatarPath;
  Map<String, dynamic> get dentalProfile => Map.unmodifiable(_dentalProfile);
  Map<String, bool> get privacySettings => Map.unmodifiable(_privacySettings);
  
  bool get isLoggedIn => _isLoggedIn;
  bool get wantsToWhitenTeeth => _wantsToWhitenTeeth;
  bool get wantsToReduceBleeding => _wantsToReduceBleeding;

  void setAvatarPath(String? path) {
    _avatarPath = path;
    if (path != null) {
      prefs.setString('user_avatar_path', path);
    } else {
      prefs.remove('user_avatar_path');
    }
    notifyListeners();
  }

  void removeAvatarImage() {
    _avatarPath = null;
    prefs.remove('user_avatar_path');
    notifyListeners();
  }

  Future<void> setLoggedIn(bool value) async {
    _isLoggedIn = value;
    await prefs.setBool('isLoggedIn', value);
    if (!value) {
      _clearLocalProfile();
      await ApiService.logout();
      await FirebaseService.signOut();
    }
    notifyListeners();
  }

  void toggleReduceBleeding(bool val) {
    _wantsToReduceBleeding = val;
    prefs.setBool('wantsToReduceBleeding', val);
    notifyListeners();
  }

  void toggleWhitenTeeth(bool val) {
    _wantsToWhitenTeeth = val;
    prefs.setBool('wantsToWhitenTeeth', val);
    notifyListeners();
  }

  Future<Map<String, dynamic>> _completeBackendSession(
    Map<String, dynamic> result,
    String fallbackEmail, {
    String? fallbackName,
    String? fallbackPhone,
    String? fallbackAge,
    String? fallbackGender,
  }) async {
    if (result['success'] == true) {
      final userData = result['data']?['user'] ?? result['data'];
      if (userData != null) {
        _name = userData['name'] ?? fallbackName ?? _name;
        _email = userData['email'] ?? fallbackEmail;
        _phone = userData['phone'] ?? fallbackPhone ?? _phone;
        _age = userData['age'] ?? fallbackAge ?? _age;
        _gender = userData['gender'] ?? fallbackGender ?? _gender;
        _uid = (userData['id'] ?? userData['_id'] ?? _email).toString();
      } else {
        if (fallbackName != null && fallbackName.isNotEmpty) _name = fallbackName;
        _email = fallbackEmail;
        if (fallbackPhone != null) _phone = fallbackPhone;
        if (fallbackAge != null) _age = fallbackAge;
        if (fallbackGender != null) _gender = fallbackGender;
        _uid = fallbackEmail.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      }
      _saveLocalProfile();
      _syncToFirebase();

      _isLoggedIn = true;
      await prefs.setBool('isLoggedIn', true);
      await fetchProfile();
      notifyListeners();
      return {'success': true, 'message': result['message'] ?? 'Authenticated successfully'};
    }

    _isLoggedIn = false;
    await prefs.setBool('isLoggedIn', false);
    notifyListeners();

    if (result['statusCode'] == 403) {
      return {
        'success': false,
        'verificationRequired': true,
        'code': 'email-not-verified',
        'statusCode': 403,
        'email': fallbackEmail,
        'message': result['message'] ??
            FirebaseService.mapAuthErrorMessage('email-not-verified'),
      };
    }

    return {
      'success': false,
      'statusCode': result['statusCode'],
      'message': result['message'] ?? 'Authentication failed',
    };
  }

  Future<Map<String, dynamic>> loginWithCredentials(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    final fbResult = await FirebaseService.signInWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    if (fbResult['success'] != true) {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'code': fbResult['code'],
        'statusCode': fbResult['code'] == 'user-not-found' ? 404 : 401,
        'message': fbResult['message'] ?? 'Authentication failed.',
      };
    }

    if (fbResult['emailVerified'] != true) {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'verificationRequired': true,
        'code': 'email-not-verified',
        'statusCode': 403,
        'email': fbResult['email'] ?? normalizedEmail,
        'message': FirebaseService.mapAuthErrorMessage('email-not-verified'),
      };
    }

    final idToken = (fbResult['idToken'] ?? '').toString();
    final result = await ApiService.login(idToken);
    if (result['success'] != true && result['statusCode'] != 403) {
      await FirebaseService.signOut();
    }
    return _completeBackendSession(result, normalizedEmail);
  }

  Future<Map<String, dynamic>> registerUser({
    required String name,
    required String email,
    required String phone,
    required String password,
    String? confirmPassword,
    String? age,
    String? gender,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final fbResult = await FirebaseService.signUpWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    if (fbResult['success'] != true) {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'code': fbResult['code'],
        'statusCode': 400,
        'message': fbResult['message'] ?? 'Registration failed',
      };
    }

    if (fbResult['emailVerified'] != true) {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'verificationRequired': true,
        'verificationEmailSent': fbResult['verificationEmailSent'] == true,
        'code': 'email-not-verified',
        'statusCode': 403,
        'email': fbResult['email'] ?? normalizedEmail,
        'message': FirebaseService.mapAuthErrorMessage('email-not-verified'),
      };
    }

    final idToken = (fbResult['idToken'] ?? '').toString();
    final result = await ApiService.signup({
      'idToken': idToken,
      'name': name.trim(),
      'phone': phone.trim(),
      'age': age ?? '25',
      'gender': gender ?? 'Other',
    });
    if (result['success'] != true && result['statusCode'] != 403) {
      await FirebaseService.signOut();
    }
    return _completeBackendSession(
      result,
      normalizedEmail,
      fallbackName: name.trim(),
      fallbackPhone: phone.trim(),
      fallbackAge: age ?? '25',
      fallbackGender: gender ?? 'Other',
    );
  }

  /// Reloads Firebase user state, obtains a fresh ID token, and completes backend authentication once verified.
  Future<Map<String, dynamic>> completeEmailVerification({
    required bool isSignup,
    String? name,
    String? phone,
    String? age,
    String? gender,
  }) async {
    final reloadResult = await FirebaseService.reloadAndGetVerifiedToken();
    if (reloadResult['success'] != true) {
      return {
        'success': false,
        'code': reloadResult['code'],
        'message': reloadResult['message'] ??
            FirebaseService.mapAuthErrorMessage('email-not-verified'),
      };
    }

    final idToken = (reloadResult['idToken'] ?? '').toString();
    final verifiedEmail =
        (reloadResult['email'] ?? _email).toString().trim().toLowerCase();

    final result = isSignup
        ? await ApiService.signup({
            'idToken': idToken,
            if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
            if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
            'age': age ?? '25',
            'gender': gender ?? 'Other',
          })
        : await ApiService.login(idToken);

    return _completeBackendSession(
      result,
      verifiedEmail,
      fallbackName: name?.trim(),
      fallbackPhone: phone?.trim(),
      fallbackAge: age,
      fallbackGender: gender,
    );
  }

  Future<Map<String, dynamic>> resendVerificationEmail() async {
    return FirebaseService.sendVerificationEmail();
  }

  Future<void> logout() async {
    await setLoggedIn(false);
  }

  String? _lastProfileUpdateError;
  String? get lastProfileUpdateError => _lastProfileUpdateError;

  Future<bool> updateProfile([
    String? name,
    String? email,
    String? phone,
    String? age,
    String? gender,
  ]) async {
    _lastProfileUpdateError = null;

    if (email != null &&
        email.trim().isNotEmpty &&
        email.trim().toLowerCase() != _email.trim().toLowerCase()) {
      _lastProfileUpdateError =
          'Email address cannot be updated directly. Email changes must be completed through verified Firebase Authentication.';
      notifyListeners();
      return false;
    }

    final nextName = (name != null && name.trim().isNotEmpty) ? name.trim() : _name;
    final nextPhone = (phone != null && phone.trim().isNotEmpty) ? phone.trim() : _phone;
    final nextAge = (age != null && age.trim().isNotEmpty) ? age.trim() : _age;
    final nextGender = (gender != null && gender.trim().isNotEmpty) ? gender.trim() : _gender;

    final res = await ApiService.updateProfile({
      'name': nextName,
      'phone': nextPhone,
      'age': nextAge,
      'gender': nextGender,
    });

    if (res['success'] == true) {
      final serverData = res['data'];
      if (serverData is Map) {
        if (serverData['name'] != null && serverData['name'].toString().trim().isNotEmpty) {
          _name = serverData['name'].toString();
        } else {
          _name = nextName;
        }
        if (serverData['email'] != null && serverData['email'].toString().trim().isNotEmpty) {
          _email = serverData['email'].toString();
        }
        if (serverData['phone'] != null) _phone = serverData['phone'].toString();
        if (serverData['age'] != null) _age = serverData['age'].toString();
        if (serverData['gender'] != null) _gender = serverData['gender'].toString();
      } else {
        _name = nextName;
        _phone = nextPhone;
        _age = nextAge;
        _gender = nextGender;
      }
      _saveLocalProfile();
      _syncToFirebase();
      notifyListeners();
      return true;
    }

    _lastProfileUpdateError =
        (res['message'] ?? 'Unable to save your changes. Please try again.').toString();
    notifyListeners();
    return false;
  }
}
