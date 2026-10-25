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
    
    _name = 'New User';
    _email = 'user@oralytics.app';
    _phone = '';
    _age = '25';
    _gender = 'Other';
    _uid = '';
    _avatarPath = null;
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

  Future<Map<String, dynamic>> loginWithCredentials(String identifier, String password) async {
    final result = await ApiService.login(identifier, password);

    if (result['success'] == true) {
      final userData = result['data']?['user'] ?? result['data'];
      if (userData != null) {
        _name = userData['name'] ?? _name;
        _email = userData['email'] ?? _email;
        _phone = userData['phone'] ?? _phone;
        _age = userData['age'] ?? _age;
        _gender = userData['gender'] ?? _gender;
        _uid = (userData['id'] ?? userData['_id'] ?? _email).toString();
        _saveLocalProfile();
        _syncToFirebase();
      }
      _isLoggedIn = true;
      await prefs.setBool('isLoggedIn', true);
      await fetchProfile();
      notifyListeners();
      return {'success': true, 'message': 'Login successful'};
    } else {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'statusCode': result['statusCode'],
        'message': result['message'] ?? 'Login failed',
      };
    }
  }

  Future<Map<String, dynamic>> loginWithPhoneOtp({
    required String phone,
    String? idToken,
    String? otp,
  }) async {
    final result = await ApiService.loginWithPhoneOtp(
      phone: phone,
      idToken: idToken,
      otp: otp,
    );

    if (result['success'] == true) {
      final userData = result['data']?['user'] ?? result['data'];
      if (userData != null) {
        _name = userData['name'] ?? _name;
        _email = userData['email'] ?? _email;
        _phone = userData['phone'] ?? _phone;
        _age = userData['age'] ?? _age;
        _gender = userData['gender'] ?? _gender;
        _uid = (userData['id'] ?? userData['_id'] ?? _phone).toString();
        _saveLocalProfile();
        _syncToFirebase();
      }
      _isLoggedIn = true;
      await prefs.setBool('isLoggedIn', true);
      await fetchProfile();
      notifyListeners();
      return {'success': true, 'message': 'Phone login successful'};
    } else {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'statusCode': result['statusCode'],
        'message': result['message'] ?? 'Phone login failed',
      };
    }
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
    final result = await ApiService.signup({
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
      'confirmPassword': confirmPassword,
      'age': age ?? '25',
      'gender': gender ?? 'Other',
    });

    if (result['success'] == true) {
      _name = name;
      _email = email;
      _phone = phone;
      if (age != null) _age = age;
      if (gender != null) _gender = gender;
      
      final userData = result['data']?['user'] ?? result['data'];
      if (userData != null && (userData['id'] != null || userData['_id'] != null)) {
        _uid = (userData['id'] ?? userData['_id']).toString();
      } else {
        _uid = email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      }
      


      _saveLocalProfile();
      _syncToFirebase();

      _isLoggedIn = true;
      await prefs.setBool('isLoggedIn', true);
      await fetchProfile();
      notifyListeners();
      return {'success': true, 'message': 'Account created successfully'};
    } else {
      _isLoggedIn = false;
      await prefs.setBool('isLoggedIn', false);
      notifyListeners();
      return {
        'success': false,
        'statusCode': result['statusCode'],
        'message': result['message'] ?? 'Registration failed',
      };
    }
  }

  Future<void> logout() async {
    await setLoggedIn(false);
  }

  Future<bool> updateProfile([
    String? name,
    String? email,
    String? phone,
    String? age,
    String? gender,
  ]) async {
    if (name != null && name.trim().isNotEmpty) _name = name.trim();
    if (email != null && email.trim().isNotEmpty) _email = email.trim();
    if (phone != null && phone.trim().isNotEmpty) _phone = phone.trim();
    if (age != null && age.trim().isNotEmpty) _age = age.trim();
    if (gender != null && gender.trim().isNotEmpty) _gender = gender.trim();
    
    _saveLocalProfile();
    _syncToFirebase();
    notifyListeners();
    
    final res = await ApiService.updateProfile({
      'name': _name,
      'email': _email,
      'phone': _phone,
      'age': _age,
      'gender': _gender,
    });

    if (res['success'] == true && res['data'] != null) {
      final serverData = res['data'];
      if (serverData['name'] != null) _name = serverData['name'];
      if (serverData['email'] != null) _email = serverData['email'];
      if (serverData['phone'] != null) _phone = serverData['phone'];
      if (serverData['age'] != null) _age = serverData['age'];
      if (serverData['gender'] != null) _gender = serverData['gender'];
      _saveLocalProfile();
      notifyListeners();
      return true;
    }
    return res['success'] == true;
  }
}
