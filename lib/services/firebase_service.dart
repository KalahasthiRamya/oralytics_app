import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase_options.dart';

class FirebaseService {
  static bool _isInitialized = false;

  static bool get isInitialized => _isInitialized;
  static FirebaseAuth get auth => FirebaseAuth.instance;
  static FirebaseFirestore get firestore => FirebaseFirestore.instance;

  static Future<void> initialize() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        _isInitialized = true;
        debugPrint("🔥 Firebase already initialized!");
        return;
      }
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _isInitialized = true;
      debugPrint("🔥 Firebase Initialized Successfully with DefaultFirebaseOptions!");
    } catch (e) {
      try {
        await Firebase.initializeApp();
        _isInitialized = true;
        debugPrint("🔥 Firebase Initialized with default platform settings!");
      } catch (e2) {
        _isInitialized = false;
        debugPrint("⚠️ Firebase initialization notice: $e2");
      }
    }
  }

  // ------------------------------------------------------------------
  // REAL FIREBASE EMAIL AUTHENTICATION
  // ------------------------------------------------------------------
  static Future<UserCredential?> signUpWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (_isInitialized) {
      try {
        final userCredential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        debugPrint("🔥 Firebase Email Signup Success: ${userCredential.user?.uid}");
        return userCredential;
      } catch (e) {
        debugPrint("⚠️ Firebase Email Signup Error: $e");
      }
    }
    return null;
  }

  static Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (_isInitialized) {
      try {
        final userCredential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        debugPrint("🔥 Firebase Email Signin Success: ${userCredential.user?.uid}");
        return userCredential;
      } catch (e) {
        debugPrint("⚠️ Firebase Email Signin Error: $e");
      }
    }
    return null;
  }

  static Future<bool> sendPasswordResetEmail(String email) async {
    if (_isInitialized) {
      try {
        await auth.sendPasswordResetEmail(email: email);
        debugPrint("🔥 Firebase Password Reset email sent to $email!");
        return true;
      } catch (e) {
        debugPrint("⚠️ Firebase Password Reset error: $e");
      }
    }
    return false;
  }

  // ------------------------------------------------------------------
  // REAL PHONE AUTHENTICATION & SMS VERIFICATION CODE DISPATCHER
  // ------------------------------------------------------------------
  static Future<void> sendPhoneVerificationCode({
    required String phoneNumber,
    required Function(String verificationId, int? resendToken) onCodeSent,
    required Function(String errorMessage) onError,
    required Function(PhoneAuthCredential credential) onAutoVerified,
  }) async {
    if (_isInitialized) {
      try {
        await auth.verifyPhoneNumber(
          phoneNumber: phoneNumber,
          timeout: const Duration(seconds: 60),
          verificationCompleted: (PhoneAuthCredential credential) async {
            debugPrint("🔥 Phone verification auto-completed!");
            onAutoVerified(credential);
          },
          verificationFailed: (FirebaseAuthException e) {
            debugPrint("⚠️ Firebase Phone Auth failed: ${e.code} - ${e.message}");
            onError(e.message ?? "Phone verification failed due to Firebase configuration or quota limits.");
          },
          codeSent: (String verificationId, int? resendToken) {
            debugPrint("🔥 Real SMS Verification Code sent to $phoneNumber!");
            onCodeSent(verificationId, resendToken);
          },
          codeAutoRetrievalTimeout: (String verificationId) {
            debugPrint("⚠️ SMS auto-retrieval timed out for ID: $verificationId");
          },
        );
        return;
      } catch (e) {
        debugPrint("Exception in sendPhoneVerificationCode: $e");
        onError("Failed to initiate SMS dispatch: $e");
        return;
      }
    }

    // Unconfigured state: explicitly report missing Firebase setup
    onError("Firebase Auth is unconfigured. Real SMS requires google-services.json (Android) / firebase_options.dart (Web) and Phone Auth enabled in Firebase Console.");
  }

  static Future<Map<String, dynamic>> verifySmsCode({
    required String verificationId,
    required String smsCode,
  }) async {
    if (verificationId.isEmpty || smsCode.isEmpty) {
      return {
        'success': false,
        'status': 'INVALID',
        'message': 'Invalid verification code or session ID.',
      };
    }

    if (_isInitialized) {
      try {
        final credential = PhoneAuthProvider.credential(
          verificationId: verificationId,
          smsCode: smsCode,
        );
        final userCredential = await auth.signInWithCredential(credential);
        debugPrint("🔥 User verified with Firebase Phone Auth: ${userCredential.user?.uid}");
        return {
          'success': true,
          'status': 'SUCCESS',
          'userCredential': userCredential,
          'message': 'Phone number verified successfully.',
        };
      } on FirebaseAuthException catch (e) {
        debugPrint("⚠️ Error verifying SMS Code via Firebase: ${e.code} - ${e.message}");
        if (e.code == 'invalid-verification-code') {
          return {
            'success': false,
            'status': 'INVALID',
            'message': 'Invalid OTP code. Please check the code and try again.',
          };
        } else if (e.code == 'session-expired') {
          return {
            'success': false,
            'status': 'EXPIRED',
            'message': 'Verification code has expired. Please request a new OTP.',
          };
        }
        return {
          'success': false,
          'status': 'FAILED',
          'message': e.message ?? 'SMS Verification failed.',
        };
      } catch (e) {
        return {
          'success': false,
          'status': 'FAILED',
          'message': 'Verification error: $e',
        };
      }
    }

    return {
      'success': false,
      'status': 'FAILED',
      'message': 'Firebase Auth is not initialized. Real SMS verification cannot proceed without Firebase configuration.',
    };
  }

  // ------------------------------------------------------------------
  // FIRESTORE CLOUD DATABASE SYNC
  // ------------------------------------------------------------------
  static Future<void> syncUserProfile({
    required String uid,
    required String name,
    required String email,
    required String phone,
    required String age,
    required String gender,
  }) async {
    if (!_isInitialized) return;
    try {
      await firestore.collection('users').doc(uid).set({
        'name': name,
        'email': email,
        'phone': phone,
        'age': age,
        'gender': gender,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint("Synced user profile to Firestore for UID: $uid");
    } catch (e) {
      debugPrint("Error syncing profile to Firestore: $e");
    }
  }

  static Future<void> syncHealthMetrics({
    required String uid,
    required int smokeFreeDays,
    required int alcoholFreeDays,
    required int hydrationStreak,
    required int oralHealthScore,
  }) async {
    if (!_isInitialized) return;
    try {
      await firestore.collection('health_data').doc(uid).set({
        'smokeFreeDays': smokeFreeDays,
        'alcoholFreeDays': alcoholFreeDays,
        'hydrationStreak': hydrationStreak,
        'oralHealthScore': oralHealthScore,
        'lastSyncedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint("Synced health metrics to Firestore for UID: $uid");
    } catch (e) {
      debugPrint("Error syncing health metrics to Firestore: $e");
    }
  }
}
