
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class FryCountAccount {
  final int id;
  final String fullName;
  final String email;
  final String username;
  final String phoneNumber;
  final String role;

  const FryCountAccount({
    required this.id,
    required this.fullName,
    required this.email,
    required this.username,
    required this.phoneNumber,
    required this.role,
  });

  factory FryCountAccount.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] ?? '').toString();

    return FryCountAccount(
      id: int.tryParse('${json['id']}') ?? 0,
      fullName: (json['full_name'] ?? 'User').toString(),
      email: email,
      username: email.contains('@') ? email.split('@').first : email,
      phoneNumber: (json['phone_number'] ?? '').toString(),
      role: (json['role'] ?? 'farmer').toString().toLowerCase(),
    );
  }

  bool get isAdmin => role == 'admin';
  bool get isFarmer => role == 'farmer';
}

enum LoginStatus {
  success,
  otpRequired,
  invalidCredentials,
  locked,
  serverError,
}

class FryCountAuthService {
  FryCountAuthService._();

  static const String _baseUrl = 'http://127.0.0.1:8000';
  static const Duration _timeout = Duration(seconds: 20);

  static const String _tokenKey = 'frycount_access_token';

static Future<void> _saveToken(String token) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_tokenKey, token);
}

  static String _lastError = '';
  static FryCountAccount? _currentAccount;
  static String? _accessToken;

  static String get lastError => _lastError;
  static FryCountAccount? get currentAccount => _currentAccount;
  static String? get accessToken => _accessToken;

  static bool get isAuthenticated =>
      _accessToken != null && _currentAccount != null;

  // Headers for authenticated API requests.
  static Map<String, String> get authHeaders => {
        'Accept': 'application/json',
        if (_accessToken != null)
          'Authorization': 'Bearer $_accessToken',
      };

  // Headers for authenticated JSON requests.
  static Map<String, String> get authenticatedJsonHeaders => {
        ...authHeaders,
        'Content-Type': 'application/json',
      };

  static Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  // =====================================================
  // REGISTER WITH PRIVACY CONSENT
  // =====================================================

  

static Future<Map<String, dynamic>> register({
  required String firstName,
  String? middleName,
  required String familyName,
  String? nameExtension,
  required DateTime birthdate,
  required List<String> positionRoles,
  String? positionOther,
  required String email,
  required String username,
  required String password,
  required bool privacyConsent,
  required int securityQuestion1Id,
  required String securityAnswer1,
  required int securityQuestion2Id,
  required String securityAnswer2,
  required int securityQuestion3Id,
  required String securityAnswer3,
}) async {
  _lastError = '';

  final normalizedEmail = email.trim().toLowerCase();
  final normalizedUsername = username.trim();

  const allowedRoles = {
    'Fish Farmer',
    'Hatchery Personnel',
    'Fisheries',
    'Other',
  };

  final normalizedRoles = positionRoles.toSet().toList();
  final normalizedOther = positionOther?.trim();

  final fullName = [
    firstName.trim(),
    if (middleName?.trim().isNotEmpty ?? false) middleName!.trim(),
    familyName.trim(),
    if (nameExtension?.trim().isNotEmpty ?? false)
      nameExtension!.trim(),
  ].join(' ');

  if (firstName.trim().isEmpty || familyName.trim().isEmpty) {
    return {
      'success': false,
      'message': 'First name and family name are required.',
    };
  }

  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
      .hasMatch(normalizedEmail)) {
    return {
      'success': false,
      'message': 'Please enter a valid email address.',
    };
  }

  if (!RegExp(r'^[A-Za-z0-9_]{6,20}$')
      .hasMatch(normalizedUsername)) {
    return {
      'success': false,
      'message':
          'Username must be 6-20 characters using letters, numbers, or underscores.',
    };
  }

  if (normalizedRoles.isEmpty ||
      normalizedRoles.length != positionRoles.length ||
      !allowedRoles.containsAll(normalizedRoles)) {
    return {
      'success': false,
      'message': 'Please select valid position or role options.',
    };
  }

  if (normalizedRoles.contains('Other') &&
      (normalizedOther == null || normalizedOther.isEmpty)) {
    return {
      'success': false,
      'message': 'Please specify your other position.',
    };
  }

  if (password.length < 8 ||
      password.length > 64 ||
      !RegExp(r'[A-Z]').hasMatch(password) ||
      !RegExp(r'[a-z]').hasMatch(password) ||
      !RegExp(r'[0-9]').hasMatch(password) ||
      !RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
    return {
      'success': false,
      'message':
          'Password must contain 8-64 characters, including uppercase, lowercase, number, and special character.',
    };
  }

  if (!privacyConsent) {
    return {
      'success': false,
      'message':
          'You must accept the Privacy Policy before registering.',
    };
  }

  if (!birthdate.isBefore(DateTime.now())) {
    return {
      'success': false,
      'message': 'Please enter a valid birthdate.',
    };
  }

  final questionIds = [
    securityQuestion1Id,
    securityQuestion2Id,
    securityQuestion3Id,
  ];

  if (questionIds.toSet().length != 3) {
    return {
      'success': false,
      'message':
          'Please select three different security questions.',
    };
  }

  if (securityAnswer1.trim().isEmpty ||
      securityAnswer2.trim().isEmpty ||
      securityAnswer3.trim().isEmpty) {
    return {
      'success': false,
      'message': 'All three security answers are required.',
    };
  }

  try {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/register'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'full_name': fullName,
            'first_name': firstName.trim(),
            'middle_name':
                middleName?.trim().isNotEmpty == true
                    ? middleName!.trim()
                    : null,
            'family_name': familyName.trim(),
            'name_extension':
                nameExtension?.trim().isNotEmpty == true
                    ? nameExtension!.trim()
                    : null,
            'birthdate':
                '${birthdate.year.toString().padLeft(4, '0')}-'
                '${birthdate.month.toString().padLeft(2, '0')}-'
                '${birthdate.day.toString().padLeft(2, '0')}',
            'position_roles': normalizedRoles,
            'position_other': normalizedRoles.contains('Other')
                ? normalizedOther
                : null,
            'email': normalizedEmail,
            'username': normalizedUsername,
            'password': password,
            'privacy_consent': privacyConsent,
            'security_question_1_id': securityQuestion1Id,
            'security_answer_1': securityAnswer1.trim(),
            'security_question_2_id': securityQuestion2Id,
            'security_answer_2': securityAnswer2.trim(),
            'security_question_3_id': securityQuestion3Id,
            'security_answer_3': securityAnswer3.trim(),
          }),
        )
        .timeout(_timeout);

    final body = _decode(response);

    if (response.statusCode == 201 ||
        response.statusCode == 200) {
      return {
        'success': true,
        'message': body['message'] ??
            'Registration successful. Please verify your email.',
        'email': body['email'] ?? normalizedEmail,
        'verification_required':
            body['verification_required'] ?? true,
        'privacy_consent_recorded':
            body['privacy_consent_recorded'] ?? true,
      };
    }

    _lastError =
        (body['detail'] ?? 'Registration failed.').toString();
  } on TimeoutException {
    _lastError = 'The server took too long to respond.';
  } on http.ClientException {
    _lastError = 'Cannot connect to FryCount server.';
  } on FormatException {
    _lastError = 'Invalid response from FryCount server.';
  } catch (e) {
    _lastError = 'Registration error: $e';
  }

  return {
    'success': false,
    'message': _lastError,
  };
}




  static Future<List<Map<String, dynamic>>> getSecurityQuestions() async {
    _lastError = '';

    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/api/auth/security-questions'),
            headers: {
              'Accept': 'application/json',
            },
          )
          .timeout(_timeout);

      final body = _decode(response);

      if (response.statusCode == 200 && body['success'] == true) {
        final questions = body['questions'];

        if (questions is List) {
          return questions
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      }

      _lastError =
          (body['detail'] ?? 'Unable to load security questions.').toString();
    } on TimeoutException {
      _lastError = 'The server took too long to respond.';
    } on http.ClientException {
      _lastError = 'Cannot connect to FryCount server.';
    } catch (e) {
      _lastError = 'Security questions error: $e';
    }

    return [];
  }



  // =====================================================
  // FORGOT PASSWORD API METHODS
  // =====================================================

  static Future<Map<String, dynamic>> generateForgotPasswordCaptcha(
    String username,
  ) async {
    return _forgotPasswordPost(
      '/api/auth/forgot-password/captcha',
      {'username': username.trim()},
    );
  }

  static Future<Map<String, dynamic>> verifyForgotPasswordCaptcha({
    required String challengeToken,
    required String username,
    required String captchaAnswer,
  }) async {
    return _forgotPasswordPost(
      '/api/auth/forgot-password/verify-captcha',
      {
        'challenge_token': challengeToken,
        'username': username.trim(),
        'captcha_answer': captchaAnswer.trim(),
      },
    );
  }

  static Future<Map<String, dynamic>> verifyForgotPasswordSecurity({
    required String challengeToken,
    required List<Map<String, dynamic>> answers,
  }) async {
    return _forgotPasswordPost(
      '/api/auth/forgot-password/verify-security',
      {
        'challenge_token': challengeToken,
        'answers': answers,
      },
    );
  }

  static Future<Map<String, dynamic>> requestForgotPasswordOtp(
    String resetToken,
  ) async {
    return _forgotPasswordPost(
      '/api/auth/forgot-password/request-otp',
      {'reset_token': resetToken},
    );
  }

  static Future<Map<String, dynamic>> verifyForgotPasswordOtp({
    required String resetToken,
    required String otp,
  }) async {
    return _forgotPasswordPost(
      '/api/auth/forgot-password/verify-otp',
      {
        'reset_token': resetToken,
        'otp': otp.trim(),
      },
    );
  }

  static Future<Map<String, dynamic>> resetForgotPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    return _forgotPasswordPost(
      '/api/auth/forgot-password/reset',
      {
        'reset_token': resetToken,
        'new_password': newPassword,
      },
    );
  }

  static Future<Map<String, dynamic>> _forgotPasswordPost(
    String endpoint,
    Map<String, dynamic> payload,
  ) async {
    _lastError = '';

    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl$endpoint'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(_timeout);

      final body = _decode(response);

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        return {
          ...body,
          'success': true,
        };
      }

      _lastError = (
        body['detail'] ?? 'Password recovery request failed.'
      ).toString();

    } on TimeoutException {
      _lastError = 'The server took too long to respond.';
    } on http.ClientException {
      _lastError = 'Cannot connect to FryCount server.';
    } catch (e) {
      _lastError = 'Password recovery error: $e';
    }

    return {
      'success': false,
      'message': _lastError,
    };
  }




  // =====================================================
  // VERIFY REGISTRATION EMAIL OTP
  // =====================================================

  static Future<Map<String, dynamic>> verifyEmail(
    String email,
    String otp,
  ) async {
    _lastError = '';

    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/verify-email'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'otp': otp.trim(),
            }),
          )
          .timeout(_timeout);

      final body = _decode(response);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message':
              body['message'] ?? 'Email verified successfully.',
        };
      }

      _lastError =
          (body['detail'] ?? 'Email verification failed.').toString();

      return {
        'success': false,
        'message': _lastError,
      };
    } on TimeoutException {
      _lastError = 'The server took too long to respond.';
    } on http.ClientException {
      _lastError = 'Cannot connect to FryCount server.';
    } catch (e) {
      _lastError = 'Cannot verify email: $e';
    }

    return {
      'success': false,
      'message': _lastError,
    };
  }

  // =====================================================
  // RESEND REGISTRATION OTP
  // =====================================================

  static Future<Map<String, dynamic>> resendRegistrationOtp(
    String email,
  ) async {
    _lastError = '';

    try {
      final response = await http
          .post(
            Uri.parse(
              '$_baseUrl/api/auth/resend-registration-otp',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
            }),
          )
          .timeout(_timeout);

      final body = _decode(response);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message':
              body['message'] ?? 'A new OTP has been sent.',
        };
      }

      _lastError =
          (body['detail'] ?? 'Could not resend OTP.').toString();

      return {
        'success': false,
        'message': _lastError,
      };
    } on TimeoutException {
      _lastError = 'The server took too long to respond.';
    } on http.ClientException {
      _lastError = 'Cannot connect to FryCount server.';
    } catch (e) {
      _lastError = 'Could not resend OTP: $e';
    }

    return {
      'success': false,
      'message': _lastError,
    };
  }

  // =====================================================
  // LOGIN WITH JWT AUTHENTICATION
  // =====================================================

 
static String? _pendingLoginEmail;

static String? get pendingLoginEmail => _pendingLoginEmail;

static Future<LoginStatus> login(
  String email,
  String password,
) async {
  _lastError = '';
  _currentAccount = null;
  _accessToken = null;
  _pendingLoginEmail = null;

  try {
    final normalizedEmail = email.trim().toLowerCase();

    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/login'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'email': normalizedEmail,
            'password': password,
          }),
        )
        .timeout(_timeout);

    final body = _decode(response);

    if (response.statusCode == 200) {
      if (body['verification_required'] == true) {
        _pendingLoginEmail =
            (body['email'] ?? normalizedEmail).toString();

        return LoginStatus.otpRequired;
      }

      final user = body['user'];
      final token = body['access_token'];

      if (user is! Map<String, dynamic>) {
        _lastError = 'Invalid user response from server.';
        return LoginStatus.serverError;
      }

      if (token is! String || token.isEmpty) {
        _lastError = 'Authentication token was not returned by the server.';
        return LoginStatus.serverError;
      }

      final account = FryCountAccount.fromJson(user);

      if (account.id <= 0) {
        _lastError = 'Invalid account ID returned by the server.';
        return LoginStatus.serverError;
      }

      _accessToken = token;
      _currentAccount = account;

      await _saveToken(token);

      return LoginStatus.success;
    }

    _lastError =
        (body['detail'] ?? 'Login failed.').toString();

    if (response.statusCode == 401) {
      return LoginStatus.invalidCredentials;
    }

    if (response.statusCode == 429) {
      return LoginStatus.locked;
    }

    return LoginStatus.serverError;
  } on TimeoutException {
    _lastError = 'The server took too long to respond.';
    return LoginStatus.serverError;
  } on http.ClientException {
    _lastError = 'Cannot connect to FryCount server.';
    return LoginStatus.serverError;
  } catch (e) {
    _lastError = 'Login error: $e';
    return LoginStatus.serverError;
  }
}




static Future<bool> verifyLoginOtp(
  String email,
  String otp,
) async {
  _lastError = '';

  if (!RegExp(r'^\d{6}$').hasMatch(otp.trim())) {
    _lastError = 'Please enter a valid 6-digit OTP.';
    return false;
  }

  try {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/verify-login-otp'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'email': email.trim().toLowerCase(),
            'otp': otp.trim(),
          }),
        )
        .timeout(_timeout);

    final body = _decode(response);

    if (response.statusCode == 200) {
      final user = body['user'];
      final token = body['access_token'];

      if (user is! Map<String, dynamic> ||
          token is! String ||
          token.isEmpty) {
        _lastError = 'Invalid verification response from server.';
        return false;
      }

      final account = FryCountAccount.fromJson(user);

      if (account.id <= 0) {
        _lastError = 'Invalid account information.';
        return false;
      }

      _accessToken = token;
      _currentAccount = account;
      await _saveToken(token);

      _pendingLoginEmail = null;
      return true;
    }

    _lastError =
        (body['detail'] ?? 'OTP verification failed.').toString();
    return false;
  } on TimeoutException {
    _lastError = 'The server took too long to respond.';
  } on http.ClientException {
    _lastError = 'Cannot connect to FryCount server.';
  } catch (e) {
    _lastError = 'OTP verification error: $e';
  }

  return false;
}



  // =====================================================
  // VERIFY ADMIN ACCESS USING JWT
  // =====================================================

  static Future<bool> verifyAdminAccess() async {
    _lastError = '';

    if (_accessToken == null || _currentAccount == null) {
      _lastError = 'Please log in first.';
      return false;
    }

    if (!_currentAccount!.isAdmin) {
      _lastError = 'Administrator access required.';
      return false;
    }

    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/api/admin/verify'),
            headers: authHeaders,
          )
          .timeout(_timeout);

      final body = _decode(response);

      if (response.statusCode == 200 &&
          body['success'] == true) {
        return true;
      }

      _lastError =
          (body['detail'] ?? 'Admin authorization failed.').toString();

      if (response.statusCode == 401) {
        await _clearSession();
        _lastError = 'Your session expired. Please log in again.';
      }

      return false;
    } on TimeoutException {
      _lastError = 'The server took too long to respond.';
    } on http.ClientException {
      _lastError = 'Cannot connect to FryCount server.';
    } catch (e) {
      _lastError = 'Admin verification error: $e';
    }

    return false;
  }
// =====================================================
// REQUEST CHANGE PASSWORD OTP
// =====================================================

static Future<Map<String, dynamic>>
    requestChangePasswordOtp() async {
  _lastError = '';

  if (!isAuthenticated) {
    _lastError = 'Please log in first.';
    return {
      'success': false,
      'message': _lastError,
    };
  }

  try {
    final response = await http
        .post(
          Uri.parse(
            '$_baseUrl/api/auth/change-password/request-otp',
          ),
          headers: authenticatedJsonHeaders,
        )
        .timeout(_timeout);

    final body = _decode(response);

    if (response.statusCode == 200) {
      return {
        'success': true,
        'message': body['message'] ??
            'Verification code sent to your email.',
      };
    }

    _lastError =
        (body['detail'] ?? 'Unable to send verification code.')
            .toString();

  } on TimeoutException {
    _lastError = 'The server took too long to respond.';
  } on http.ClientException {
    _lastError = 'Cannot connect to FryCount server.';
  } catch (e) {
    _lastError = 'OTP request error: $e';
  }

  return {
    'success': false,
    'message': _lastError,
  };
}

// =====================================================
// RESTORE SAVED LOGIN SESSION
// =====================================================

static Future<bool> restoreSession() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);

    if (savedToken == null || savedToken.isEmpty) {
      await _clearSession();
      return false;
    }

    _accessToken = savedToken;

    final response = await http
        .get(
          Uri.parse('$_baseUrl/api/auth/me'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $savedToken',
          },
        )
        .timeout(_timeout);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      if (data is Map<String, dynamic> &&
          data['success'] == true &&
          data['user'] is Map<String, dynamic>) {
        _currentAccount = FryCountAccount.fromJson(
          data['user'] as Map<String, dynamic>,
        );

        _lastError = '';
        return true;
      }
    }

    if (response.statusCode == 401 ||
        response.statusCode == 403) {
      await _clearSession();
      return false;
    }

    _lastError = 'Unable to restore session. Please try again.';
    return false;
  } catch (e) {
    _lastError = 'Unable to connect to the server.';
    return false;
  }
}
// =====================================================
// CONFIRM CHANGE PASSWORD
// =====================================================

static Future<Map<String, dynamic>> confirmChangePassword({
  required String otp,
  required String newPassword,
}) async {
  _lastError = '';

  if (!isAuthenticated) {
    _lastError = 'Please log in first.';
    return {
      'success': false,
      'message': _lastError,
    };
  }

  if (!RegExp(r'^\d{6}$').hasMatch(otp.trim())) {
    _lastError = 'Please enter a valid 6-digit OTP.';
    return {
      'success': false,
      'message': _lastError,
    };
  }

  if (newPassword.length < 8 || newPassword.length > 128) {
    _lastError = 'Password must be 8 to 128 characters.';
    return {
      'success': false,
      'message': _lastError,
    };
  }

  try {
    final response = await http
        .post(
          Uri.parse(
            '$_baseUrl/api/auth/change-password/confirm',
          ),
          headers: authenticatedJsonHeaders,
          body: jsonEncode({
            'otp': otp.trim(),
            'new_password': newPassword,
          }),
        )
        .timeout(_timeout);

    final body = _decode(response);

    if (response.statusCode == 200 &&
        body['success'] == true) {
      return {
        'success': true,
        'message': body['message'] ??
            'Password changed successfully.',
      };
    }

    _lastError =
        (body['detail'] ?? 'Unable to change password.')
            .toString();

  } on TimeoutException {
    _lastError = 'The server took too long to respond.';
  } on http.ClientException {
    _lastError = 'Cannot connect to FryCount server.';
  } catch (e) {
    _lastError = 'Password update error: $e';
  }

  return {
    'success': false,
    'message': _lastError,
  };
}




  // =====================================================
  // UPDATE DISPLAY NAME
  // =====================================================

  static Future<Map<String, dynamic>> updateDisplayName(
    String fullName,
  ) async {
    _lastError = '';

    if (!isAuthenticated) {
      _lastError = 'Please log in first.';
      return {
        'success': false,
        'message': _lastError,
      };
    }

    final normalizedName = fullName.trim();

    if (normalizedName.length < 2 ||
        normalizedName.length > 150) {
      _lastError = 'Name must be 2 to 150 characters.';
      return {
        'success': false,
        'message': _lastError,
      };
    }

    try {
      final response = await http
          .put(
            Uri.parse(
              '$_baseUrl/api/user/profile/display-name',
            ),
            headers: authenticatedJsonHeaders,
            body: jsonEncode({
              'full_name': normalizedName,
            }),
          )
          .timeout(_timeout);

      final body = _decode(response);

      if (response.statusCode == 200) {
        final updatedName =
            (body['full_name'] ?? normalizedName).toString();

        final account = _currentAccount!;

        _currentAccount = FryCountAccount(
          id: account.id,
          fullName: updatedName,
          email: account.email,
          username: account.username,
          phoneNumber: account.phoneNumber,
          role: account.role,
        );

        return {
          'success': true,
          'message': body['message'] ??
              'Display name updated successfully.',
          'full_name': updatedName,
        };
      }

      _lastError =
          (body['detail'] ?? 'Unable to update display name.')
              .toString();
    } on TimeoutException {
      _lastError = 'The server took too long to respond.';
    } on http.ClientException {
      _lastError = 'Cannot connect to FryCount server.';
    } catch (e) {
      _lastError = 'Display name update error: $e';
    }

    return {
      'success': false,
      'message': _lastError,
    };
  }

  // =====================================================
  // ACCOUNT HELPERS
  // =====================================================

  static String? getName(String email) {
    return _currentAccount?.email == email.trim().toLowerCase()
        ? _currentAccount?.fullName
        : null;
  }

  static FryCountAccount? getAccount(String email) {
    return _currentAccount?.email == email.trim().toLowerCase()
        ? _currentAccount
        : null;
  }

// =====================================================
// LOGOUT
// =====================================================

static Future<void> _clearSession() async {
  final prefs = await SharedPreferences.getInstance();

  await prefs.remove(_tokenKey);

  _currentAccount = null;
  _accessToken = null;
}

static Future<void> logout() async {
  await _clearSession();
  _lastError = '';
}
}