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

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String email,
    required String password,
  })? debugSignUpOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String email,
    required String password,
  })? debugSignInOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function()? debugSendEmailVerificationOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function()? debugReloadAndVerifyOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function(String email)?
      debugSendPasswordResetOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String currentPassword,
    required String newPassword,
  })? debugChangePasswordOverride;

  @visibleForTesting
  static Future<void> Function()? debugSignOutOverride;

  @visibleForTesting
  static Future<String?> Function({bool forceRefresh})? debugGetIdTokenOverride;

  static Future<void> initialize() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        _isInitialized = true;
        debugPrint("Firebase already initialized.");
        return;
      }
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _isInitialized = true;
      debugPrint("Firebase initialized successfully with DefaultFirebaseOptions.");
    } catch (e) {
      try {
        await Firebase.initializeApp();
        _isInitialized = true;
        debugPrint("Firebase initialized with default platform settings.");
      } catch (e2) {
        _isInitialized = false;
        debugPrint("Firebase initialization notice: $e2");
      }
    }
  }

  /// Maps FirebaseAuthException error codes to clear, user-friendly messages.
  static String mapAuthErrorMessage(String code, [String? fallbackMessage]) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
        return 'No account was found for this email address. Please sign up first.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email address or password. Please check your credentials.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Please sign in.';
      case 'email-not-verified':
        return 'Email verification required. Please click the verification link in your inbox, then refresh to continue.';
      case 'weak-password':
        return 'Password is too weak. Please choose a stronger password (at least 6 characters).';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled in Firebase Authentication Console.';
      case 'requires-recent-login':
        return 'For your security, please sign out and sign back in before changing your password.';
      default:
        return (fallbackMessage != null && fallbackMessage.trim().isNotEmpty)
            ? fallbackMessage.trim()
            : 'Authentication failed ($code). Please try again.';
    }
  }

  // ------------------------------------------------------------------
  // FIREBASE EMAIL / PASSWORD AUTHENTICATION
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> signUpWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (debugSignUpOverride != null) {
      return debugSignUpOverride!(email: email, password: password);
    }

    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized) {
      return {
        'success': false,
        'code': 'firebase-unconfigured',
        'message': 'Authentication service is unavailable on this device.',
      };
    }

    try {
      final userCredential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = userCredential.user;
      if (user == null) {
        return {
          'success': false,
          'code': 'missing-user',
          'message': 'Could not create your Firebase account. Please try again.',
        };
      }

      bool verificationEmailSent = false;
      if (!user.emailVerified) {
        try {
          await user.sendEmailVerification();
          verificationEmailSent = true;
        } catch (_) {
          verificationEmailSent = false;
        }
      }

      final idToken = user.emailVerified ? await user.getIdToken(true) : null;
      return {
        'success': true,
        'uid': user.uid,
        'email': user.email ?? email.trim().toLowerCase(),
        'emailVerified': user.emailVerified,
        'verificationEmailSent': verificationEmailSent,
        'idToken': ?idToken,
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'code': e.code,
        'message': mapAuthErrorMessage(e.code, e.message),
      };
    } catch (_) {
      return {
        'success': false,
        'code': 'unknown-error',
        'message': 'Unable to create account right now. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (debugSignInOverride != null) {
      return debugSignInOverride!(email: email, password: password);
    }

    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized) {
      return {
        'success': false,
        'code': 'firebase-unconfigured',
        'message': 'Authentication service is unavailable on this device.',
      };
    }

    try {
      final userCredential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = userCredential.user;
      if (user == null) {
        return {
          'success': false,
          'code': 'missing-user',
          'message': 'Could not sign in right now. Please try again.',
        };
      }

      if (!user.emailVerified) {
        return {
          'success': true,
          'uid': user.uid,
          'email': user.email ?? email.trim().toLowerCase(),
          'emailVerified': false,
        };
      }

      final idToken = await user.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        return {
          'success': false,
          'code': 'missing-id-token',
          'message': 'Could not obtain a verified session token from Firebase.',
        };
      }
      return {
        'success': true,
        'uid': user.uid,
        'email': user.email ?? email.trim().toLowerCase(),
        'emailVerified': true,
        'idToken': idToken,
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'code': e.code,
        'message': mapAuthErrorMessage(e.code, e.message),
      };
    } catch (_) {
      return {
        'success': false,
        'code': 'unknown-error',
        'message': 'Unable to sign in right now. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> sendVerificationEmail() async {
    if (debugSendEmailVerificationOverride != null) {
      return debugSendEmailVerificationOverride!();
    }

    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized) {
      return {
        'success': false,
        'code': 'firebase-unconfigured',
        'message': 'Authentication service is unavailable on this device.',
      };
    }

    final user = auth.currentUser;
    if (user == null) {
      return {
        'success': false,
        'code': 'no-current-user',
        'message': 'Please sign in first to resend your verification email.',
      };
    }

    try {
      await user.sendEmailVerification();
      return {
        'success': true,
        'message': 'Verification email sent to ${user.email}. Please check your inbox and spam folder.',
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'code': e.code,
        'message': mapAuthErrorMessage(e.code, e.message),
      };
    } catch (_) {
      return {
        'success': false,
        'code': 'unknown-error',
        'message': 'Could not send verification email right now. Please try again.',
      };
    }
  }

  /// Reloads the current Firebase user and obtains a fresh ID token with updated `email_verified` claims.
  static Future<Map<String, dynamic>> reloadAndGetVerifiedToken() async {
    if (debugReloadAndVerifyOverride != null) {
      return debugReloadAndVerifyOverride!();
    }

    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized) {
      return {
        'success': false,
        'code': 'firebase-unconfigured',
        'message': 'Authentication service is unavailable on this device.',
      };
    }

    final user = auth.currentUser;
    if (user == null) {
      return {
        'success': false,
        'code': 'no-current-user',
        'message': 'Your sign-in session expired. Please sign in again.',
      };
    }

    try {
      await user.reload();
      final refreshedUser = auth.currentUser;
      if (refreshedUser == null) {
        return {
          'success': false,
          'code': 'no-current-user',
          'message': 'Your sign-in session expired. Please sign in again.',
        };
      }

      if (!refreshedUser.emailVerified) {
        return {
          'success': false,
          'emailVerified': false,
          'code': 'email-not-verified',
          'message':
              'Your email is not verified yet. Please click the verification link in your inbox, then tap refresh.',
        };
      }

      final freshToken = await refreshedUser.getIdToken(true);
      if (freshToken == null || freshToken.isEmpty) {
        return {
          'success': false,
          'code': 'missing-id-token',
          'message': 'Could not obtain a refreshed Firebase ID token.',
        };
      }

      return {
        'success': true,
        'emailVerified': true,
        'uid': refreshedUser.uid,
        'email': refreshedUser.email ?? '',
        'idToken': freshToken,
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'code': e.code,
        'message': mapAuthErrorMessage(e.code, e.message),
      };
    } catch (_) {
      return {
        'success': false,
        'code': 'unknown-error',
        'message': 'Could not verify your email status right now. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> sendPasswordResetEmail(String email) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      return {
        'success': false,
        'code': 'invalid-email',
        'message': 'Please enter your registered email address.',
      };
    }

    if (debugSendPasswordResetOverride != null) {
      return debugSendPasswordResetOverride!(trimmedEmail);
    }

    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized) {
      return {
        'success': false,
        'code': 'firebase-unconfigured',
        'message': 'Password reset service is currently unavailable. Please check your connection.',
      };
    }

    try {
      await auth.sendPasswordResetEmail(email: trimmedEmail);
      return {
        'success': true,
        'message':
            'If an account exists for that email address, Firebase has sent a password reset link. Please check your inbox and spam folder.',
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'code': e.code,
        'message': mapAuthErrorMessage(e.code, e.message),
      };
    } catch (_) {
      return {
        'success': false,
        'code': 'unknown-error',
        'message': 'Could not send password reset email. Please try again later.',
      };
    }
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (debugChangePasswordOverride != null) {
      return debugChangePasswordOverride!(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    }

    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized) {
      return {
        'success': false,
        'code': 'firebase-unconfigured',
        'message': 'Authentication service is unavailable.',
      };
    }

    final user = auth.currentUser;
    if (user == null || user.email == null) {
      return {
        'success': false,
        'code': 'no-current-user',
        'message': 'No active Firebase email session found. Please sign in again.',
      };
    }

    try {
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
      return {
        'success': true,
        'message': 'Password updated successfully.',
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'code': e.code,
        'message': mapAuthErrorMessage(e.code, e.message),
      };
    } catch (_) {
      return {
        'success': false,
        'code': 'unknown-error',
        'message': 'Failed to update password. Please try again.',
      };
    }
  }

  static Future<String?> getFreshIdToken({bool forceRefresh = false}) async {
    if (debugGetIdTokenOverride != null) {
      return debugGetIdTokenOverride!(forceRefresh: forceRefresh);
    }
    if (!_isInitialized) return null;
    try {
      return await auth.currentUser?.getIdToken(forceRefresh);
    } catch (_) {
      return null;
    }
  }

  static bool get hasActiveAuthUser {
    if (!_isInitialized) return false;
    try {
      return auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  static bool get isCurrentUserEmailVerified {
    if (!_isInitialized) return false;
    try {
      return auth.currentUser?.emailVerified ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> signOut() async {
    if (debugSignOutOverride != null) {
      await debugSignOutOverride!();
      return;
    }
    if (!_isInitialized) return;
    try {
      await auth.signOut();
    } catch (_) {}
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
    } catch (e) {
      debugPrint("Error syncing health metrics to Firestore: $e");
    }
  }
}
