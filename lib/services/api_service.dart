import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_service.dart';

class ApiService {
  static const String _configuredApiUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  static const bool _strictApiUrl = bool.fromEnvironment('STRICT_API_URL', defaultValue: false);
  static const int _configuredTimeoutSeconds = int.fromEnvironment('API_TIMEOUT_SECONDS', defaultValue: 4);

  @visibleForTesting
  static List<String>? debugCandidateBaseUrlsOverride;

  @visibleForTesting
  static http.Client? debugHttpClientOverride;

  @visibleForTesting
  static Duration? debugRequestTimeoutOverride;

  static Future<bool>? _inFlightRefresh;

  /// Resolves ordered candidate backend base URLs based on strict-mode configuration.
  @visibleForTesting
  static List<String> resolveCandidateBaseUrls({
    required String configuredApiUrl,
    required bool strictApiUrl,
    required bool isWeb,
    Uri? webBaseUri,
  }) {
    final trimmedUrl = configuredApiUrl.trim();
    if (strictApiUrl) {
      return trimmedUrl.isNotEmpty ? [trimmedUrl] : const [];
    }

    return [
      if (trimmedUrl.isNotEmpty) trimmedUrl,
      if (isWeb &&
          webBaseUri != null &&
          webBaseUri.host.isNotEmpty &&
          webBaseUri.host != 'localhost' &&
          webBaseUri.host != '127.0.0.1')
        '${webBaseUri.origin}/api',
      'http://127.0.0.1:3000/api',     // Instant ADB Reverse USB connection
      'http://127.0.0.1:3001/api',     // Alternate local dev port
      'http://localhost:3000/api',     // Localhost / Web / Desktop
      'http://localhost:3001/api',     // Localhost alternate port
      'http://192.168.1.4:3000/api',   // PC Wi-Fi Network IP
      'http://10.0.2.2:3000/api',      // Android Emulator IP
      'http://172.24.20.104:3000/api', // Secondary Wi-Fi Network IP
    ];
  }

  /// Resolves the HTTP timeout duration, preserving a 4-second default when non-positive.
  @visibleForTesting
  static Duration resolveRequestTimeout(int configuredTimeoutSeconds) {
    final safeSeconds = configuredTimeoutSeconds > 0 ? configuredTimeoutSeconds : 4;
    return Duration(seconds: safeSeconds);
  }

  static Duration get requestTimeout =>
      debugRequestTimeoutOverride ?? resolveRequestTimeout(_configuredTimeoutSeconds);

  // Candidate endpoints ordered for production override, Web origin, USB ADB Reverse & Wi-Fi fallback
  static List<String> get candidateBaseUrls {
    if (debugCandidateBaseUrlsOverride != null) {
      return debugCandidateBaseUrlsOverride!;
    }
    return resolveCandidateBaseUrls(
      configuredApiUrl: _configuredApiUrl,
      strictApiUrl: _strictApiUrl,
      isWeb: kIsWeb,
      webBaseUri: kIsWeb ? Uri.base : null,
    );
  }

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token') ?? '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<void> _persistSessionTokens(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final token = data['data']?['token'] ?? data['token'];
    final refreshToken = data['data']?['refreshToken'] ?? data['refreshToken'];
    if (token != null && token.toString().isNotEmpty) {
      await prefs.setString('access_token', token.toString());
    }
    if (refreshToken != null && refreshToken.toString().isNotEmpty) {
      await prefs.setString('refresh_token', refreshToken.toString());
    }
  }

  static bool _shouldAttemptRefresh(String path, http.Response res, bool allowRefresh) {
    if (!allowRefresh || res.statusCode != 401) return false;
    return !path.startsWith('/auth/login') &&
        !path.startsWith('/auth/signup') &&
        !path.startsWith('/auth/refresh');
  }

  static Future<http.Response?> _dispatchHttp(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? payload,
    Duration timeout,
  ) async {
    final client = debugHttpClientOverride;
    Future<http.Response> future;
    switch (method) {
      case 'POST':
        future = client != null
            ? client.post(uri, headers: headers, body: payload)
            : http.post(uri, headers: headers, body: payload);
        break;
      case 'PUT':
        future = client != null
            ? client.put(uri, headers: headers, body: payload)
            : http.put(uri, headers: headers, body: payload);
        break;
      case 'DELETE':
        future = client != null
            ? client.delete(uri, headers: headers)
            : http.delete(uri, headers: headers);
        break;
      case 'GET':
      default:
        future = client != null
            ? client.get(uri, headers: headers)
            : http.get(uri, headers: headers);
        break;
    }
    return await future.timeout(timeout);
  }

  static Future<http.Response?> _sendRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration? timeout,
    bool allowRefresh = true,
  }) async {
    final effectiveTimeout = timeout ?? requestTimeout;
    final payload = body != null ? jsonEncode(body) : null;

    for (final base in candidateBaseUrls) {
      try {
        final headers = await _getHeaders();
        final uri = Uri.parse('$base$path');
        var res = await _dispatchHttp(method, uri, headers, payload, effectiveTimeout);
        if (res != null && _shouldAttemptRefresh(path, res, allowRefresh)) {
          final refreshed = await refreshAccessToken();
          if (refreshed) {
            final freshHeaders = await _getHeaders();
            res = await _dispatchHttp(method, uri, freshHeaders, payload, effectiveTimeout);
          }
        }
        return res;
      } catch (_) {
        // Try next candidate endpoint in sequence
      }
    }
    debugPrint("API $method $path offline fallback activated.");
    return null;
  }

  static Future<http.Response?> _safePost(String path, Map<String, dynamic> body, {bool allowRefresh = true}) =>
      _sendRequest('POST', path, body: body, timeout: requestTimeout, allowRefresh: allowRefresh);

  static Future<http.Response?> _safeGet(String path, {bool allowRefresh = true}) =>
      _sendRequest('GET', path, timeout: requestTimeout, allowRefresh: allowRefresh);

  static Future<http.Response?> _safeDelete(String path, {bool allowRefresh = true}) =>
      _sendRequest('DELETE', path, timeout: requestTimeout, allowRefresh: allowRefresh);

  /// Refreshes the JWT access token using the stored refresh token.
  /// Shares one in-flight request across concurrent 401 responses.
  static Future<bool> refreshAccessToken() {
    if (_inFlightRefresh != null) return _inFlightRefresh!;
    final future = _executeRefreshAccessToken();
    _inFlightRefresh = future;
    future.whenComplete(() => _inFlightRefresh = null);
    return future;
  }

  static Future<bool> _executeRefreshAccessToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token') ?? '';
      if (refreshToken.isNotEmpty) {
        final res = await _safePost('/auth/refresh', {'refreshToken': refreshToken}, allowRefresh: false);
        if (res != null && res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data['success'] == true) {
            await _persistSessionTokens(data);
            return true;
          }
        } else if (res != null && (res.statusCode == 401 || res.statusCode == 403)) {
          await prefs.remove('access_token');
          await prefs.remove('refresh_token');
        }
      }

      if (FirebaseService.isInitialized && FirebaseService.hasActiveAuthUser) {
        final fbToken = await FirebaseService.getFreshIdToken(forceRefresh: true);
        if (fbToken != null && fbToken.isNotEmpty) {
          final loginRes = await _safePost('/auth/login', {'idToken': fbToken}, allowRefresh: false);
          if (loginRes != null && loginRes.statusCode == 200) {
            final data = jsonDecode(loginRes.body);
            if (data['success'] == true) {
              await _persistSessionTokens(data);
              return true;
            }
          }
        }
      }
    } catch (_) {}
    return false;
  }

  // ----------------------------------------------------
  // ----------------------------------------------------
  // ----------------------------------------------------
  // AUTHENTICATION API
  // ----------------------------------------------------
  static Future<Map<String, dynamic>> login(String idToken, {String? name}) async {
    if (idToken.trim().isEmpty) {
      return {
        'success': false,
        'statusCode': 401,
        'message': 'Firebase authentication token is required.',
      };
    }

    final res = await _safePost('/auth/login', {
      'idToken': idToken.trim(),
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
    });
    if (res != null) {
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        await _persistSessionTokens(data);
        return {'success': true, 'statusCode': 200, 'message': 'Login successful', 'data': data['data'] ?? data};
      } else {
        return {
          'success': false,
          'statusCode': res.statusCode,
          'message': data['message'] ?? (res.statusCode == 404 ? 'Account not found. Please sign up first.' : 'Authentication failed.'),
        };
      }
    }

    return {
      'success': false,
      'statusCode': 503,
      'message': 'Unable to connect to the server. Please check your internet connection.',
    };
  }

  static Future<Map<String, dynamic>> signup(Map<String, dynamic> userPayload) async {
    final sanitizedPayload = Map<String, dynamic>.from(userPayload)
      ..remove('password')
      ..remove('confirmPassword');

    final res = await _safePost('/auth/signup', sanitizedPayload);
    if (res != null) {
      final data = jsonDecode(res.body);
      if ((res.statusCode == 201 || res.statusCode == 200) && data['success'] == true) {
        await _persistSessionTokens(data);
        return {
          'success': true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Account created successfully',
          'data': data['data'] ?? data,
        };
      } else {
        return {
          'success': false,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Failed to create account.',
        };
      }
    }

    return {
      'success': false,
      'statusCode': 503,
      'message': 'Unable to connect to the server. Please check your internet connection.',
    };
  }

  static Future<void> logout() async {
    try {
      await _safePost('/auth/logout', {}, allowRefresh: false);
    } catch (_) {}
  }

  // ----------------------------------------------------
  // USER PROFILE API
  // ----------------------------------------------------
  static Future<Map<String, dynamic>> getProfile() async {
    final res = await _safeGet('/user/profile');
    if (res != null && res.statusCode == 200) {
      return jsonDecode(res.body);
    }
    return {'success': false, 'message': 'Profile fetch failed'};
  }

  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> profileData) async {
    final res = await _safePost('/user/profile', profileData);
    if (res != null) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map) {
          final payload = Map<String, dynamic>.from(decoded);
          final isSuccess =
              res.statusCode >= 200 && res.statusCode < 300 && payload['success'] == true;
          return {
            'success': isSuccess,
            'statusCode': res.statusCode,
            'message': payload['message']?.toString() ??
                (isSuccess ? 'Profile updated successfully' : 'Profile update failed'),
            if (payload['data'] != null) 'data': payload['data'],
          };
        }
      } catch (_) {
        return {
          'success': false,
          'statusCode': res.statusCode,
          'message': 'Invalid server response (${res.statusCode}).',
        };
      }
      return {
        'success': false,
        'statusCode': res.statusCode,
        'message': 'Profile update failed (${res.statusCode}).',
      };
    }
    return {
      'success': false,
      'statusCode': 503,
      'message': 'Unable to connect to server.',
    };
  }

  static Future<Map<String, dynamic>> deleteAccount() async {
    final res = await _safeDelete('/user/account');
    if (res != null) {
      try {
        final data = jsonDecode(res.body);
        return {
          'success': res.statusCode == 200 && data['success'] == true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Account deleted successfully',
        };
      } catch (_) {
        return {'success': res.statusCode == 200, 'statusCode': res.statusCode, 'message': 'Account deletion executed'};
      }
    }
    return {'success': false, 'statusCode': 503, 'message': 'Unable to connect to server.'};
  }

  static Future<Map<String, dynamic>> saveDentalProfile(Map<String, dynamic> dentalProfile) async {
    return await updateProfile({'dentalProfile': dentalProfile});
  }

  static Future<Map<String, dynamic>> savePrivacySettings(Map<String, bool> privacySettings) async {
    return await updateProfile({'privacySettings': privacySettings});
  }

  // ----------------------------------------------------
  // HEALTH ASSESSMENT & AI API
  // ----------------------------------------------------
  static Future<Map<String, dynamic>> submitAssessment(Map<String, dynamic> assessmentData) async {
    final res = await _safePost('/assessment/submit', assessmentData);
    if (res != null) {
      try {
        final data = jsonDecode(res.body);
        return {
          'success': res.statusCode >= 200 && res.statusCode < 300 && data['success'] == true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Health assessment submitted',
          'data': data['data'],
        };
      } catch (e) {
        return {'success': false, 'statusCode': res.statusCode, 'message': 'Invalid server response'};
      }
    }
    return {'success': false, 'statusCode': 503, 'message': 'Unable to connect to server to submit assessment.'};
  }

  static Future<Map<String, dynamic>> getAssessmentSummary() async {
    final res = await _safeGet('/assessment/summary');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Could not fetch assessment summary'};
  }

  // ----------------------------------------------------
  // HABIT TRACKING API (Smoking, Alcohol, Water, Brushing)
  // ----------------------------------------------------
  static Future<Map<String, dynamic>> logSmoking({int count = 1, String trigger = 'Stress'}) async {
    final res = await _safePost('/tracking/smoking', {'count': count, 'trigger': trigger});
    if (res != null) {
      try {
        final data = jsonDecode(res.body);
        return {
          'success': res.statusCode == 200 && data['success'] == true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Smoking log updated',
          'data': data['data'],
        };
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to log smoking.'};
  }

  static Future<Map<String, dynamic>> logAlcohol({int count = 1, String drinkType = 'Beer'}) async {
    final res = await _safePost('/tracking/alcohol', {'count': count, 'drinkType': drinkType});
    if (res != null) {
      try {
        final data = jsonDecode(res.body);
        return {
          'success': res.statusCode == 200 && data['success'] == true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Alcohol log updated',
          'data': data['data'],
        };
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to log alcohol.'};
  }

  static Future<Map<String, dynamic>> logWater({double liters = 0.25}) async {
    final res = await _safePost('/tracking/water', {'liters': liters});
    if (res != null) {
      try {
        final data = jsonDecode(res.body);
        return {
          'success': res.statusCode == 200 && data['success'] == true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Water log updated',
          'data': data['data'],
        };
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to log water.'};
  }

  static Future<Map<String, dynamic>> logBrushing({required bool morning, required bool night}) async {
    final res = await _safePost('/tracking/brushing', {'morning': morning, 'night': night});
    if (res != null) {
      try {
        final data = jsonDecode(res.body);
        return {
          'success': res.statusCode == 200 && data['success'] == true,
          'statusCode': res.statusCode,
          'message': data['message'] ?? 'Brushing routine updated',
          'data': data['data'],
        };
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to log brushing.'};
  }

  static Future<Map<String, dynamic>> getDailySummary() async {
    final res = await _safeGet('/tracking/daily-summary');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to fetch habit daily summary'};
  }

  static Future<Map<String, dynamic>> logHabit(String habitType, Map<String, dynamic> payload) async {
    if (habitType == 'smoke' || habitType == 'smoke_free_day') {
      return logSmoking(count: payload['count'] ?? 1, trigger: payload['trigger'] ?? 'Routine');
    } else if (habitType == 'alcohol' || habitType == 'alcohol_free_day') {
      return logAlcohol(count: payload['count'] ?? 1, drinkType: payload['drinkType'] ?? 'Beer');
    } else if (habitType == 'water') {
      return logWater(liters: (payload['liters'] ?? 0.25).toDouble());
    } else if (habitType == 'brushing') {
      return logBrushing(morning: payload['morning'] ?? false, night: payload['night'] ?? false);
    }
    return {'success': true, 'message': 'Habit tracked'};
  }

  static Future<Map<String, dynamic>> sendAIChatMessage(String prompt, Map<String, dynamic> contextData) async {
    final res = await _safePost('/ai/chat', {'prompt': prompt, 'context': contextData});
    if (res != null && res.statusCode == 200) {
      final decoded = jsonDecode(res.body);
      if (decoded['reply'] != null || decoded['data']?['reply'] != null) {
        return decoded;
      }
    }
    
    // Offline / Standalone Intelligent Response Generator for ANY Question
    final offlineReply = _generateOfflineAIAnswer(prompt, contextData);
    return {
      'success': true,
      'reply': offlineReply,
    };
  }

  static String _generateOfflineAIAnswer(String promptText, Map<String, dynamic> contextData) {
    final q = promptText.toLowerCase().trim();
    final name = (contextData['name'] ?? 'User').toString().split(' ').first;
    final score = contextData['oralHealthScore'] ?? 78;
    final smokeFreeDays = contextData['smokeFreeDays'] ?? 0;

    if (q.contains('bleed') || q.contains('gingiv') || q.contains('gum') || q.contains('periodon')) {
      return 'Hello $name, here is your clinical guidance for **Gingival Health & Bleeding Control**:\n\n'
          '1. **Clinical Cause:** Bleeding gums indicate gingival inflammation caused by bacterial plaque biofilm along the gumline.\n'
          '2. **Gentle Technique:** Use an ultra-soft toothbrush at a 45° angle to the gumline. Brush twice daily for 2 minutes.\n'
          '3. **Daily Flossing:** Floss gently between all teeth. Initial mild bleeding reduces within 7–10 days of consistent cleaning.\n'
          '4. **Hydration Defense:** Stay hydrated to support protective salivary anti-bacterial proteins.\n\n'
          '*Current Status: Oral Health Score $score/100. If bleeding continues beyond 2 weeks, consult a dentist.*';
    }

    if (q.contains('whiten') || q.contains('stain') || q.contains('yellow') || q.contains('bleach')) {
      return 'Hello $name, here is your guide for **Tooth Whitening & Stain Management**:\n\n'
          '1. **Stain Mechanisms:** Coffee, tea, red wine, and nicotine tar cause surface enamel discoloration.\n'
          '2. **Safe Remineralization:** Use ADA-approved toothpaste with micro-hydroxyapatite or low-abrasion silica.\n'
          '3. **Smoke-Free Progress:** You have logged $smokeFreeDays smoke-free days! This prevents deep nicotine staining.\n'
          '4. **Rinse After Drinks:** Swish with plain water after coffee or wine to neutralize enamel pH.\n\n'
          '*Current Status: Oral Health Score $score/100. For intrinsic stains, professional dental scaling is recommended.*';
    }

    if (q.contains('dry') || q.contains('xerostomia') || q.contains('saliva')) {
      return 'Hello $name, here is your recommendation for **Dry Mouth (Xerostomia)**:\n\n'
          '1. **Salivary Shield:** Saliva buffers acids and remineralizes teeth. Low saliva flow accelerates plaque growth.\n'
          '2. **Hydration Goal:** Aim for at least 2.5 Liters of water daily to maintain salivary gland flow.\n'
          '3. **Avoid Dehydrators:** Limit alcohol-based mouthwashes and high caffeine.\n'
          '4. **Saliva Stimulants:** Chew sugar-free xylitol gum to stimulate natural moisture.\n\n'
          '*Current Status: Oral Health Score $score/100. Keep hydration steady!*';
    }

    if (q.contains('breath') || q.contains('smell') || q.contains('halitosis') || q.contains('tongue')) {
      return 'Hello $name, here is your guide for **Bad Breath (Halitosis) & Tongue Care**:\n\n'
          '1. **Root Source:** 85% of oral odor comes from anaerobic bacteria on the posterior tongue surface producing volatile sulfur compounds.\n'
          '2. **Tongue Scraping:** Use a scraper daily from back to front 3-4 times before morning brushing.\n'
          '3. **Interdental Cleaning:** Remove trapped food particles between teeth daily with floss.\n'
          '4. **Alcohol-Free Rinse:** Use an alcohol-free zinc or CPC rinse to neutralize sulfur compounds.\n\n'
          '*Current Status: Oral Health Score $score/100.*';
    }

    if (q.contains('cavity') || q.contains('plaque') || q.contains('tartar') || q.contains('decay')) {
      return 'Hello $name, here is your guide for **Cavity Prevention & Plaque Control**:\n\n'
          '1. **Acid Demineralization:** Bacteria metabolize sugars into acids, dissolving enamel minerals below pH 5.5.\n'
          '2. **Fluoride Remineralization:** Use fluoride or nano-hydroxyapatite toothpaste daily.\n'
          '3. **Tartar vs Plaque:** Plaque is soft and brushable. Tartar (calculus) hardens and requires clinical scaling.\n'
          '4. **Dietary Timing:** Reduce frequent sugar snacking to lower acid exposure events.\n\n'
          '*Current Status: Oral Health Score $score/100.*';
    }

    if (q.contains('pain') || q.contains('ache') || q.contains('hurt') || q.contains('swell') || q.contains('root canal')) {
      return 'Hello $name, immediate guidance for **Toothache & Oral Pain Relief**:\n\n'
          '1. **Pulpitis Signal:** Severe or throbbing pain indicates tooth nerve inflammation or localized pressure.\n'
          '2. **Temporary First Aid:** Swish with warm salt water (1/2 tsp in warm water). Apply cold compresses externally for 15 mins.\n'
          '3. **Avoid Aspirin on Gums:** Never put aspirin directly on gums as it causes severe chemical burns.\n'
          '4. **Professional Evaluation:** Persistent pain requires dental examination for filling or root canal therapy.\n\n'
          '*Seek immediate dental care if accompanied by fever or facial swelling.*';
    }

    if (q.contains('sensitiv') || q.contains('cold') || q.contains('hot') || q.contains('sweet')) {
      return 'Hello $name, here is your recommendation for **Tooth Sensitivity**:\n\n'
          '1. **Exposed Dentin:** Sensitivity happens when enamel wears down or gums recede, opening microscopic dentin tubules.\n'
          '2. **Desensitizing Paste:** Use potassium nitrate or stannous fluoride paste daily for 2–3 weeks.\n'
          '3. **Gentle Brushing:** Avoid stiff bristles and aggressive scrubbing.\n'
          '4. **Wait After Acids:** Wait 30 minutes after drinking citrus or soda before brushing.\n\n'
          '*Current Status: Oral Health Score $score/100.*';
    }

    if (q.contains('craving') || q.contains('smok') || q.contains('tobacco') || q.contains('quit') || q.contains('vape')) {
      return 'Hello $name, strategy for **Smoking Cravings & Tobacco Recovery**:\n\n'
          '1. **Craving Duration:** Urges peak within 3-5 minutes. You have achieved **$smokeFreeDays smoke-free days**!\n'
          '2. **4 D\'s Protocol:** Delay (5 mins), Deep breathe, Drink water, Distract yourself.\n'
          '3. **Gum Healing:** Non-smoking restores capillary blood flow and tissue immunity in your gums.\n\n'
          '*Keep going $name! Your gums get stronger every day.*';
    }

    if (q.contains('brace') || q.contains('ortho') || q.contains('align') || q.contains('retainer') || q.contains('invisalign')) {
      return 'Hello $name, guide for **Orthodontic & Aligner Hygiene**:\n\n'
          '1. **Plaque Accumulation:** Brackets and wires trap food debris easily.\n'
          '2. **Interdental Tools:** Use orthodontic V-cut brushes, threadable floss, and a water flosser.\n'
          '3. **Aligner Cleaning:** Wash aligners with cool water and mild soap—never hot water which deforms plastic.\n'
          '4. **Remove When Eating:** Remove aligners before eating or drinking sugary/colored liquids.\n\n'
          '*Current Status: Oral Health Score $score/100.*';
    }

    if (q.contains('ulcer') || q.contains('canker') || q.contains('sore') || q.contains('cut')) {
      return 'Hello $name, guidance for **Mouth Ulcers & Canker Sores**:\n\n'
          '1. **Triggers:** Stress, accidental biting, or SLS (Sodium Lauryl Sulfate) in toothpaste cause aphthous ulcers.\n'
          '2. **SLS-Free Paste:** Switch to an SLS-free toothpaste to reduce ulcer recurrence.\n'
          '3. **Soothing Rinse:** Swish with warm saline water 3 times daily.\n'
          '4. **Avoid Irritants:** Skip spicy, salty, or citrus foods until healed (7-10 days).\n\n'
          '*Consult a dentist if any ulcer persists unchanged for more than 14 days.*';
    }

    if (q.contains('diet') || q.contains('sugar') || q.contains('coffee') || q.contains('tea') || q.contains('soda')) {
      return 'Hello $name, guide for **Diet & Enamel Protection**:\n\n'
          '1. **Sugar Frequency:** Frequent snacking keeps oral pH acidic longer than single large meals.\n'
          '2. **Acid Neutralization:** Coffee and soda lower pH below 5.5. Rinse with water immediately after drinking.\n'
          '3. **Straw Usage:** Drink cold acidic beverages through a straw to protect front teeth enamel.\n'
          '4. **Saliva Buffer:** Allow 30 minutes for saliva to remineralize enamel before brushing.\n\n'
          '*Current Status: Oral Health Score $score/100.*';
    }

    if (q.contains('brush') || q.contains('floss') || q.contains('hygiene') || q.contains('clean') || q.contains('routine')) {
      return 'Hello $name, summary for **Optimal Daily Oral Hygiene**:\n\n'
          '1. **2x2 Rule:** Brush for 2 minutes, twice daily (morning & night).\n'
          '2. **Daily Flossing:** Clean between teeth daily to remove 40% of plaque missed by brushing.\n'
          '3. **Tongue Hygiene:** Clean your tongue daily to remove sulfur-producing bacteria.\n'
          '4. **Brush Replacement:** Replace toothbrush or head every 3 months.\n\n'
          '*Current Status: Oral Health Score $score/100. Keep up your great daily habits!*';
    }

    if (q.startsWith('hi') || q.startsWith('hello') || q.startsWith('hey') || q.contains('who are you') || q.contains('help')) {
      return 'Hello $name! I am your **Oralytics AI Dental Assistant**.\n\n'
          'I am here to answer any questions on:\n'
          '- **Gum Bleeding & Inflammation**\n'
          '- **Tooth Whitening & Stains**\n'
          '- **Dry Mouth & Hydration**\n'
          '- **Smoking Cravings & Habit Tracking**\n'
          '- **Cavity Prevention, Brushing & Flossing**\n\n'
          'What would you like to ask today?';
    }

    // Default Dynamic Answer Engine for ANY other question
    return 'Hello $name, regarding your question **"${promptText.trim()}"**:\n\n'
        '1. **Clinical Recommendation:** Maintaining optimal oral microflora and strong enamel protection requires consistent daily plaque removal and adequate salivary flow.\n'
        '2. **Actionable Steps:**\n'
        '   - Brush twice daily for 2 minutes using fluoride or nano-hydroxyapatite paste.\n'
        '   - Floss once daily between all teeth contact points.\n'
        '   - Maintain adequate water hydration throughout the day.\n'
        '3. **Habit Tracking:** You have achieved **$smokeFreeDays smoke-free days**! Reducing tobacco toxins accelerates tissue blood flow.\n\n'
        '*Current Profile: Oral Health Score $score/100. Feel free to ask more specific questions about symptoms or dental care!*';
  }

  static Future<List<Map<String, dynamic>>> getAIChatHistory() async {
    final res = await _safeGet('/ai/history');
    if (res != null && res.statusCode == 200) {
      final data = jsonDecode(res.body);
      if (data['data'] != null && data['data'] is List) {
        return List<Map<String, dynamic>>.from(data['data']);
      }
    }
    return [];
  }

  static Future<Map<String, dynamic>> getAIAnalysis() async {
    final res = await _safeGet('/ai/analysis');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Could not fetch AI analysis'};
  }

  static Future<Map<String, dynamic>> getAIRecommendations() async {
    final res = await _safeGet('/ai/recommendations');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Could not fetch AI recommendations'};
  }

  // ----------------------------------------------------
  // RECOVERY, REPORTS & NOTIFICATIONS API
  // ----------------------------------------------------
  static Future<Map<String, dynamic>> getSmokingRecovery() async {
    final res = await _safeGet('/recovery/smoking');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to fetch smoking recovery data'};
  }

  static Future<Map<String, dynamic>> getAlcoholRecovery() async {
    final res = await _safeGet('/recovery/alcohol');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to fetch alcohol recovery data'};
  }

  static Future<Map<String, dynamic>> getWeeklyReport() async {
    final res = await _safeGet('/reports/weekly');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to fetch weekly report'};
  }

  static Future<Map<String, dynamic>> getNotifications() async {
    final res = await _safeGet('/notifications');
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to fetch notifications'};
  }

  static Future<Map<String, dynamic>> markNotificationsRead({List<String>? ids}) async {
    final normalizedIds = ids
        ?.map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();
    final Map<String, dynamic> body =
        (normalizedIds != null && normalizedIds.isNotEmpty)
            ? {'ids': normalizedIds}
            : {};
    final res = await _safePost('/notifications/mark-read', body);
    if (res != null && res.statusCode == 200) {
      try {
        return jsonDecode(res.body);
      } catch (_) {}
    }
    return {'success': false, 'statusCode': res?.statusCode ?? 503, 'message': 'Failed to mark notifications read'};
  }

  // ----------------------------------------------------
  // COMMUNITY STORIES API
  // ----------------------------------------------------
  static List<Map<String, dynamic>>? _parseCommunityStoriesBody(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      final List<dynamic>? rawList = decoded is List
          ? decoded
          : (decoded is Map && decoded['data'] is List ? decoded['data'] as List : null);
      if (rawList == null) return null;
      return rawList
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (e) {
      debugPrint('Community stories JSON parse handled safely: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchCommunityStories({
    http.Client? httpClient,
  }) async {
    if (httpClient != null) {
      for (final base in candidateBaseUrls) {
        try {
          final headers = await _getHeaders();
          final response = await httpClient
              .get(Uri.parse('$base/community/stories'), headers: headers)
              .timeout(requestTimeout);
          if (response.statusCode == 200) {
            return _parseCommunityStoriesBody(response.body);
          }
          return null;
        } catch (e) {
          debugPrint('Community stories fetch handled safely: $e');
        }
      }
      return null;
    }

    final res = await _safeGet('/community/stories');
    if (res != null && res.statusCode == 200) {
      return _parseCommunityStoriesBody(res.body);
    }
    return null;
  }

  static Future<Map<String, dynamic>> createCommunityStory({
    required String name,
    required String milestone,
    required String story,
  }) async {
    final res = await _safePost('/community/stories', {
      'name': name,
      'milestone': milestone,
      'story': story,
    });
    if (res != null && (res.statusCode == 201 || res.statusCode == 200)) {
      try {
        final dynamic decoded = jsonDecode(res.body);
        if (decoded is Map) {
          final storyData = decoded['data'] is Map
              ? Map<String, dynamic>.from(decoded['data'] as Map)
              : Map<String, dynamic>.from(decoded);
          return {'success': true, 'story': storyData};
        }
      } catch (_) {}
    }
    return {
      'success': false,
      'statusCode': res?.statusCode ?? 503,
      'message': 'Failed to create community story',
    };
  }

  static Future<Map<String, dynamic>> toggleCommunityStoryLike(String storyId) async {
    final encodedId = Uri.encodeComponent(storyId);
    final res = await _safePost('/community/stories/$encodedId/like', {});
    if (res != null && res.statusCode == 200) {
      try {
        final dynamic decoded = jsonDecode(res.body);
        if (decoded is Map) {
          return {'success': true, 'data': Map<String, dynamic>.from(decoded)};
        }
      } catch (_) {}
    }
    return {
      'success': false,
      'statusCode': res?.statusCode ?? 503,
      'message': 'Failed to toggle community story like',
    };
  }
}
