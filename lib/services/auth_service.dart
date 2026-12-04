import 'dart:async';
import 'push_service.dart';
import 'supabase_config.dart';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'report_service.dart';
import 'response_service.dart';
import 'adoption_service.dart';
import 'application_service.dart';
import 'content_report_service.dart';
import 'notification_service.dart';
import '../utils/theme_controller.dart';
import 'rescuer_service.dart';

// ===============================
// AUTH SERVICE (Supabase)
// ===============================
// Sign up, log in, log out, forgot password and change password, using
// Supabase Auth. Passwords are handled by Supabase (stored hashed); the app
// never saves them.
//
// Every account has a row in the `profiles` table (created automatically by
// the database on sign up) with the user's name and role (user / admin).
// Admins can only be assigned in the Supabase dashboard, never from the app.

/// An error with a message that can be shown to the user as-is.
class AuthFailure implements Exception {
  final String message;
  final bool emailNotConfirmed;

  const AuthFailure(this.message, {this.emailNotConfirmed = false});

  @override
  String toString() => message;
}

/// Result of checking the saved session when the app opens.
enum SessionStatus { none, ready, offline, restricted }

class AuthService {
  static SupabaseClient get _db => Supabase.instance.client;

  // Details of the logged-in user, loaded from `profiles` after log in.
  static String? _name;
  static bool _isAdmin = false;
  static bool _isRestricted = false;
  static int _userCount = 0;

  // True only while someone is logged in and their profile is loaded.
  static bool _sessionActive = false;
  static bool get sessionActive => _sessionActive;

  // ---------------------------------------------------------------- Current user

  static User? get _user => _db.auth.currentUser;

  static String? get currentUserId => _user?.id;

  static String? get currentEmail => _user?.email?.toLowerCase();

  static String get currentName => _name ?? '';

  static bool get isCurrentAdmin => _user != null && _isAdmin;

  static bool get isCurrentRestricted => _isRestricted;

  // True right after a NEW account is made (email code verified, or Google
  // account setup finished). Home then says "Welcome," instead of
  // "Welcome back,". Resets on log out and when the app is reopened.
  static bool _justJoined = false;
  static bool get justJoined => _justJoined;

  // New Google account that has not finished "Complete your account" yet.
  static bool _needsSetup = false;
  static bool get needsAccountSetup => _needsSetup && !_isAdmin;

  /// False for accounts made with Google that never set a password, so
  /// Settings hides Change Password for them.
  static bool get hasPassword {
    final dynamic providers = _user?.appMetadata['providers'];
    if (providers is List) return providers.contains('email');
    return (_user?.appMetadata['provider'] ?? 'email') == 'email';
  }

  // Profile photo (`avatars` bucket). Null = no photo yet.
  static String? _avatarPath;

  /// Web link of the profile photo. Drawers and Profile listen to this.
  static final ValueNotifier<String?> avatarUrl = ValueNotifier<String?>(null);

  /// Goes up when the user's name changes (Profile > edit name), so Home,
  /// Profile and the drawer show the new name.
  static final ValueNotifier<int> nameChanges = ValueNotifier<int>(0);

  static void _setAvatar(String? path) {
    _avatarPath = path;
    avatarUrl.value =
    path == null ? null : _db.storage.from('avatars').getPublicUrl(path);
  }

  /// Number of registered regular users (admin dashboard).
  static int get userCount => _userCount;

  /// Goes up when the registered-users count is reloaded (admin Dashboard).
  static final ValueNotifier<int> userCountChanges = ValueNotifier<int>(0);

  // ---------------------------------------------------------------- Log in / out

  /// Logs in and loads the user's profile. Throws [AuthFailure].
  static Future<void> logIn(String email, String password) async {
    endSession(); // forget the previous account's data first
    await _run(() => _db.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    ));
    await _loadProfile();
    if (_isRestricted) {
      await signOut();
      throw const AuthFailure('Your account has been restricted.');
    }
    _sessionActive = true;
    unawaited(PushService.register());
  }

  /// App start: checks the session saved on the phone.
  /// Only logs out when the SERVER says the session is invalid, the
  /// account was deleted, or it is restricted. No internet = offline.
  static Future<SessionStatus> restoreSession() async {
    final Session? session = _db.auth.currentSession;
    if (session == null) return SessionStatus.none;
    try {
      // The access token only lasts 1 hour. After a few days it has
      // expired, so get a new one with the saved refresh token FIRST.
      // Otherwise the server answers "expired" and a valid login would be
      // mistaken for an invalid one.
      if (session.isExpired) await _db.auth.refreshSession();
      await _db.auth.getUser();
      await _fetchProfile();
    } on AuthException catch (e) {
      debugPrint('Restore session: ${e.code} ${e.statusCode} ${e.message}');
      if (_isSessionGone(e)) {
        await signOut();
        return SessionStatus.none;
      }
      return SessionStatus.offline;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST116') {
        // No profile row: the account was deleted.
        await signOut();
        return SessionStatus.none;
      }
      return SessionStatus.offline;
    } catch (e) {
      debugPrint('Restore session error: $e');
      return SessionStatus.offline;
    }

    if (_isRestricted) {
      await signOut();
      return SessionStatus.restricted;
    }
    _sessionActive = true;
    unawaited(PushService.register());
    return SessionStatus.ready;
  }

  /// True only when the server says the saved login can no longer be used
  /// (logged out elsewhere, refresh token used up, account deleted or
  /// banned). Network problems and a busy server are NOT a reason to log out.
  static bool _isSessionGone(AuthException e) {
    if (e is AuthRetryableFetchException) return false;
    if (e is AuthSessionMissingException) return true;
    const Set<String> goneCodes = {
      'refresh_token_not_found',
      'refresh_token_already_used',
      'session_not_found',
      'session_expired',
      'user_not_found',
      'user_banned',
    };
    if (goneCodes.contains(e.code)) return true;
    final String? s = e.statusCode;
    return s == '400' || s == '401' || s == '403' || s == '404';
  }

  /// Clears everything remembered about the logged-in user (details and
  /// cached reports/stats) so the next account never sees old data.
  static void endSession() {
    resetToLightMode(); // dark mode is for the user side only
    _name = null;
    _isAdmin = false;
    _isRestricted = false;
    _needsSetup = false;
    _justJoined = false;
    _userCount = 0;
    _sessionActive = false;
    _setAvatar(null);
    ReportService.reset();
    ResponseService.reset();
    AdoptionService.reset();
    ApplicationService.reset();
    ContentReportService.reset();
    NotificationService.reset();
    RescuerService.reset();
  }

  static Future<void> signOut() async {
    await PushService.unregister(); // habang may session pa
    endSession();
    // Also forget the Google account, so the picker shows next time.
    if (_googleReady != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    try {
      await _db.auth.signOut();
    } catch (e) {
      // Still logged out on this phone even if the server can't be reached.
      debugPrint('Sign out error: $e');
    }
  }

  // ---------------------------------------------------------------- Google

  // GoogleSignIn must be set up once before it is used.
  static Future<void>? _googleReady;
  static Future<void> _initGoogle() =>
      _googleReady ??= GoogleSignIn.instance.initialize(
        serverClientId: SupabaseConfig.googleWebClientId,
      );

  /// Shows the Google account picker inside the app, then logs in to
  /// Supabase with the Google ID token. A new Google user gets an account
  /// automatically. Returns false if the user closed the picker.
  /// Throws [AuthFailure].
  static Future<bool> signInWithGoogle() async {
    if (kIsWeb) {
      throw const AuthFailure('Google sign-in works in the Android app.');
    }
    endSession(); // forget the previous account's data first

    final GoogleSignInAccount account;
    try {
      await _initGoogle();
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      debugPrint('Google sign-in error: ${e.code} ${e.description}');
      throw const AuthFailure(
          'Could not sign in with Google. Please try again.');
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Could not sign in with Google. Please try again.');
    }

    final String? idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthFailure(
          'Could not sign in with Google. Please try again.');
    }

    // Optional: lets Supabase double-check the Google login.
    String? accessToken;
    try {
      final authorization = await account.authorizationClient
          .authorizationForScopes(const ['email', 'profile']);
      accessToken = authorization?.accessToken;
    } catch (_) {
      accessToken = null;
    }

    await _run(() => _db.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    ));
    await _loadProfile();
    if (_isRestricted) {
      await signOut();
      throw const AuthFailure('Your account has been restricted.');
    }
    _sessionActive = true;
    unawaited(PushService.register());
    return true;
  }

  /// "Complete your account" for a new Google account. Pass
  /// [rescuerApplication] (same keys as [signUp]) for a Professional
  /// Rescuer, or null for a Community Member. Throws [AuthFailure].
  static Future<void> completeAccountSetup(
      Map<String, String>? rescuerApplication) async {
    final Map<String, String> r = rescuerApplication ?? const {};
    try {
      await _db.rpc('complete_account_setup', params: {
        'p_organization': r['organization'],
        'p_role_in_org': r['role_in_org'],
        'p_contact_person': r['contact_person'],
        'p_contact_number': r['contact_number'],
        'p_official_page': r['official_page'],
      });
    } catch (e) {
      debugPrint('Complete account error: $e');
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Could not save your account. Please try again.');
    }
    _needsSetup = false;
    _justJoined = true;
  }

  // ---------------------------------------------------------------- Sign up

  /// Creates an account. If [rescuerApplication] is given (Professional
  /// Rescuer), the database also saves a pending Verified Rescuer
  /// application. Keys: organization, role_in_org, contact_person,
  /// contact_number, official_page. Throws [AuthFailure].
  ///
  /// Returns true when the user must now enter the code that was emailed
  /// (Confirm email is ON in Supabase). Returns false when Confirm email is
  /// OFF: then the user is logged out and the app asks them to log in.
  static Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    Map<String, String>? rescuerApplication,
  }) async {
    final AuthResponse res = await _run(() => _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': name.trim(),
        if (rescuerApplication != null)
          'rescuer_application': rescuerApplication,
      },
    ));

    // When the email is already used, Supabase may return a user with no
    // identities instead of an error.
    final List<UserIdentity>? identities = res.user?.identities;
    if (res.user != null && identities != null && identities.isEmpty) {
      throw const AuthFailure('An account with this email already exists.');
    }

    // Confirm email ON: there is no session yet. The user enters the code.
    if (res.session == null) return true;

    // Confirm email OFF: log out, the app asks the user to log in.
    await signOut();
    return false;
  }

  /// Sign up, step 2: checks the code from the email. When it is right the
  /// email is verified and the user is logged in. Throws [AuthFailure].
  static Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    endSession(); // forget the previous account's data first
    await _run(() => _db.auth.verifyOTP(
      type: OtpType.signup,
      email: email.trim(),
      token: code.trim(),
    ));
    await _loadProfile();
    if (_isRestricted) {
      await signOut();
      throw const AuthFailure('Your account has been restricted.');
    }
    _sessionActive = true;
    _justJoined = true;
    unawaited(PushService.register());
  }

  /// Sends a new verification codeto the email.
  static Future<void> resendSignupCode(String email) async {
    await _run(() => _db.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
    ));
  }

  // ---------------------------------------------------------------- Passwords

  /// Forgot password, step 1: emails a reset code to the user.
  /// For privacy, Supabase doesn't say whether the email has an account.
  static Future<void> sendPasswordResetCode(String email) async {
    await _run(() => _db.auth.resetPasswordForEmail(email.trim()));
  }

  /// Forgot password, step 2: checks the code from the email, then saves
  /// the new password. The user is logged out afterwards.
  static Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _run(() => _db.auth.verifyOTP(
      type: OtpType.recovery,
      email: email.trim(),
      token: code.trim(),
    ));
    await _run(() => _db.auth.updateUser(UserAttributes(password: newPassword)));
    await signOut();
  }

  /// Settings > Change Password. Checks the current password first.
  static Future<void> changePassword(
      String currentPassword,
      String newPassword,
      ) async {
    final String? email = currentEmail;
    if (email == null) throw const AuthFailure('Please log in first.');

    try {
      await _run(() => _db.auth.signInWithPassword(
        email: email,
        password: currentPassword,
      ));
    } on AuthFailure catch (e) {
      if (e.message == _wrongLogin) {
        throw const AuthFailure('Your current password is incorrect.');
      }
      rethrow;
    }
    await _run(() => _db.auth.updateUser(UserAttributes(password: newPassword)));
  }

  // ---------------------------------------------------------------- Profile

  /// Loads the profile. Throws the raw error if it fails.
  static Future<void> _fetchProfile() async {
    final Map<String, dynamic> row = await _db
        .from('profiles')
        .select('full_name, role, is_restricted, avatar_path, needs_setup')
        .eq('id', currentUserId!)
        .single();

    _name = row['full_name'] as String?;
    _isAdmin = row['role'] == 'admin';
    _isRestricted = row['is_restricted'] == true;
    _needsSetup = row['needs_setup'] == true;
    _setAvatar(row['avatar_path'] as String?);
    if (_isAdmin) await refreshUserCount();
  }

  /// Uploads a new profile photo and saves it to the profile. The old
  /// photo is deleted. A new file name each time avoids old cached images.
  static Future<void> saveAvatar(Uint8List bytes, String fileName) async {
    final String? uid = currentUserId;
    if (uid == null || currentName.trim().isEmpty) {
      throw const AuthFailure('Please log in again.');
    }
    if (bytes.length > 5 * 1024 * 1024) {
      throw const AuthFailure(
          'The photo is too large. Please choose one under 5 MB.');
    }

    const Map<String, String> types = {
      'jpg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'heic': 'image/heic',
    };
    String ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    if (ext == 'jpeg') ext = 'jpg';
    if (!types.containsKey(ext)) ext = 'jpg';

    final String path = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final String? oldPath = _avatarPath;

    try {
      await _db.storage.from('avatars').uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: types[ext]),
      );
      await _db.rpc('update_my_profile', params: {
        'p_full_name': currentName,
        'p_avatar_path': path,
      });
    } catch (e) {
      debugPrint('Save avatar error: $e');
      try {
        await _db.storage.from('avatars').remove([path]);
      } catch (_) {}
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Could not save the photo. Please try again.');
    }

    _setAvatar(path);
    if (oldPath != null) {
      try {
        await _db.storage.from('avatars').remove([oldPath]);
      } catch (_) {}
    }
  }

  /// Profile > edit name. Saves the new name (the photo stays the same).
  /// Throws [AuthFailure].
  static Future<void> updateName(String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) throw const AuthFailure('Please enter your name.');
    if (trimmed.length > 80) {
      throw const AuthFailure('Please use 80 characters or fewer.');
    }
    try {
      await _db.rpc('update_my_profile', params: {
        'p_full_name': trimmed,
        'p_avatar_path': _avatarPath, // keep the current photo
      });
    } catch (e) {
      debugPrint('Update name error: $e');
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Could not save your name. Please try again.');
    }
    _name = trimmed;
    nameChanges.value++;
  }

  /// Removes the profile photo (back to the default icon).
  static Future<void> removeAvatar() async {
    final String? oldPath = _avatarPath;
    if (oldPath == null || currentName.trim().isEmpty) return;
    try {
      await _db.rpc('update_my_profile', params: {
        'p_full_name': currentName,
        'p_avatar_path': null,
      });
    } catch (e) {
      debugPrint('Remove avatar error: $e');
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Could not remove the photo. Please try again.');
    }
    _setAvatar(null);
    try {
      await _db.storage.from('avatars').remove([oldPath]);
    } catch (_) {}
  }

  /// Used by Log In: logs out and shows a message if it fails.
  static Future<void> _loadProfile() async {
    try {
      await _fetchProfile();
    } catch (e) {
      debugPrint('Load profile error: $e');
      await signOut();
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Could not load your account. Please try again.');
    }
  }

  /// Admins only: reloads the number of registered users.
  static Future<void> refreshUserCount() async {
    try {
      final dynamic counts = await _db.rpc('admin_dashboard_counts');
      _userCount = (counts['registered_users'] as num?)?.toInt() ?? 0;
      userCountChanges.value++;
    } catch (e) {
      debugPrint('User count error: $e');
    }
  }

  // ---------------------------------------------------------------- Errors

  static const String _wrongLogin = 'Incorrect email or password.';
  static const String _noInternet =
      'No internet connection. Please check your connection and try again.';

  /// Runs a Supabase call and turns its errors into friendly messages.
  static Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AuthException catch (e) {
      debugPrint('Auth error: ${e.code} ${e.statusCode} ${e.message}');
      throw AuthFailure(
        _friendly(e),
        emailNotConfirmed: e.code == 'email_not_confirmed',
      );
    } catch (e) {
      debugPrint('Auth error: $e');
      throw AuthFailure(_isNetworkError(e)
          ? _noInternet
          : 'Something went wrong. Please try again.');
    }
  }

  static String _friendly(AuthException e) {
    final String code = e.code ?? '';
    final String msg = e.message.toLowerCase();

    if (msg.contains('database error')) {
      return 'Could not create the account. Please check your details '
          'and try again.';
    }
    if (_isNetworkError(e) ||
        (e is AuthRetryableFetchException && e.statusCode == null)) {
      return _noInternet;
    }
    if (e is AuthRetryableFetchException) {
      return 'The server is busy right now. Please try again in a moment.';
    }
    if (code == 'invalid_credentials' || msg.contains('invalid login')) {
      return _wrongLogin;
    }
    if (code == 'user_already_exists' ||
        code == 'email_exists' ||
        msg.contains('already registered')) {
      return 'An account with this email already exists.';
    }
    if (code == 'email_not_confirmed') {
      return 'Please confirm your email first.';
    }
    if (code == 'otp_expired' || msg.contains('token')) {
      return 'The code is wrong or has expired. Please request a new one.';
    }
    if (code == 'same_password') {
      return 'Your new password must be different from your current one.';
    }
    if (code == 'weak_password') {
      return 'Password is too weak. Use at least 6 characters.';
    }
    if (code.startsWith('over_') || e.statusCode == '429') {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }
    if (msg.contains('database error')) {
      return 'Could not create the account. Please check your details '
          'and try again.';
    }
    return e.message;
  }

  static bool _isNetworkError(Object e) {
    final String s = e.toString();
    return s.contains('SocketException') ||
        s.contains('Failed host lookup') ||
        s.contains('ClientException') ||
        s.contains('Connection refused') ||
        s.contains('XMLHttpRequest');
  }
}