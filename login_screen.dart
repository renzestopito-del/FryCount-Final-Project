
import 'dart:math';
import 'login_otp_verification_screen.dart' as login_otp;
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'forgot_password_screen.dart';

const Color deepTeal = Color(0xFF244A40);
const Color mintGreen = Color(0xFF70C58B);
const Color brightGreen = Color(0xFF287C3B);
const Color creamWhite = Color(0xFFF7FCF6);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _captchaController = TextEditingController();

  bool _hidePassword = true;
  bool _rememberMe = false;
  bool _isRobotVerified = false;
  bool _isLoading = false;

  String _captchaCode = '';
  static const String _captchaCharacters =
      'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  

  @override
  void initState() {
    super.initState();
    _generateCaptcha();
  }

  void _generateCaptcha() {
    final random = Random.secure();

    _captchaCode = List.generate(6, (_) {
      return _captchaCharacters[
          random.nextInt(_captchaCharacters.length)];
    }).join();

    _captchaController.clear();
    _isRobotVerified = false;
  }

  void _refreshCaptcha() {
    setState(_generateCaptcha);
  }

  void _verifyCaptcha() {
    final enteredCode =
        _captchaController.text.trim().toUpperCase();

    if (enteredCode.isEmpty) {
      _showMessage(
        'Verification required',
        'Please enter the security code.',
      );
      return;
    }

    if (enteredCode != _captchaCode) {
      setState(_generateCaptcha);

      _showMessage(
        'Verification failed',
        'The code does not match. A new code has been generated.',
      );
      return;
    }

    setState(() => _isRobotVerified = true);

    _showMessage(
      'Verification successful',
      'You may now log in.',
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: deepTeal,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 650;

          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/login_background.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) {
                  return const ColoredBox(
                    color: deepTeal,
                  );
                },
              ),
              Container(
                color: deepTeal.withValues(alpha: 0.28),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(mobile ? 16 : 28),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: 430),
                      child: _buildLoginCard(mobile),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLoginCard(bool mobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 22 : 30,
        vertical: mobile ? 22 : 30,
      ),
      decoration: BoxDecoration(
        color: creamWhite.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.set_meal_rounded,
                  color: brightGreen,
                  size: 28,
                ),
                const SizedBox(width: 8),
                const Text(
                  'FryCount',
                  style: TextStyle(
                    color: brightGreen,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'Welcome back',
              style: TextStyle(
                color: Color(0xFF26382D),
                fontSize: 25,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Log in to monitor your milkfish fry samples '
              'and access your analysis history.',
              style: TextStyle(
                color: Color(0xFF627166),
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Email',
              style: TextStyle(
                color: Color(0xFF45564A),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: _inputDecoration(
                hint: 'Enter your email',
                icon: Icons.mail_outline_rounded,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your email address.';
                }

                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                    .hasMatch(value.trim())) {
                  return 'Please enter a valid email address.';
                }

                return null;
              },
            ),
            const SizedBox(height: 13),
            const Text(
              'Password',
              style: TextStyle(
                color: Color(0xFF45564A),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            TextFormField(
              controller: _passwordController,
              obscureText: _hidePassword,
              autofillHints: const [AutofillHints.password],
              decoration: _inputDecoration(
                hint: 'Enter your password',
                icon: Icons.lock_outline_rounded,
              ).copyWith(
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() {
                      _hidePassword = !_hidePassword;
                    });
                  },
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: const Color(0xFF68766B),
                    size: 19,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your password.';
                }
                return null;
              },
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 25,
                  child: Checkbox(
                    value: _rememberMe,
                    activeColor: brightGreen,
                    materialTapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                    onChanged: (value) {
                      setState(() {
                        _rememberMe = value ?? false;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text(
                    'Remember me',
                    style: TextStyle(
                      color: Color(0xFF5B6B60),
                      fontSize: 11,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _forgotPassword,
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: Size.zero,
                    tapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Forgot?',
                    style: TextStyle(
                      color: brightGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),

            // SECURITY VERIFICATION CAPTCHA
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF4FBF5),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: _isRobotVerified
                      ? brightGreen
                      : const Color(0xFFCFE4D2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isRobotVerified
                            ? Icons.verified_user_rounded
                            : Icons.shield_outlined,
                        color: brightGreen,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Security Verification',
                          style: TextStyle(
                            color: deepTeal,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (_isRobotVerified)
                        const Text(
                          'Verified',
                          style: TextStyle(
                            color: brightGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 53,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFD8E9DA),
                            ),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFFFFFFF),
                                Color(0xFFEAF7EC),
                              ],
                            ),
                          ),
                          child: Text(
                            _captchaCode,
                            style: const TextStyle(
                              color: Color(0xFF174B2B),
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              fontStyle: FontStyle.italic,
                              letterSpacing: 5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 42,
                        height: 42,
                        child: OutlinedButton(
                          onPressed: _refreshCaptcha,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: brightGreen,
                            side: const BorderSide(
                              color: Color(0xFFCFE4D2),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Icon(
                            Icons.refresh_rounded,
                            size: 21,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Type the characters shown above',
                    style: TextStyle(
                      color: Color(0xFF45564A),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _captchaController,
                          enabled: !_isRobotVerified,
                          textCapitalization:
                              TextCapitalization.characters,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            hintText: 'Enter verification code',
                            hintStyle:
                                const TextStyle(fontSize: 11),
                            prefixIcon: const Icon(
                              Icons.keyboard_alt_outlined,
                              size: 17,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFD9E1D9),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFD9E1D9),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      SizedBox(
                        height: 42,
                        child: ElevatedButton(
                          onPressed: _isRobotVerified
                              ? null
                              : _verifyCaptcha,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: brightGreen,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: mintGreen,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            _isRobotVerified ? 'Done' : 'Verify',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: brightGreen,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      brightGreen.withValues(alpha: 0.6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 21,
                        height: 21,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Log In',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 15),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'New here? ',
                    style: TextStyle(
                      color: Color(0xFF647166),
                      fontSize: 11,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pushNamed(context, '/register');
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Create an account',
                      style: TextStyle(
                        color: brightGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/',
                    (route) => false,
                  );
                },
                icon: const Icon(
                  Icons.home_outlined,
                  size: 15,
                ),
                label: const Text(
                  'Back to Home',
                  style: TextStyle(fontSize: 11),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: brightGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF9AA69C),
        fontSize: 12,
      ),
      prefixIcon: Icon(
        icon,
        color: const Color(0xFF68766B),
        size: 19,
      ),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 13,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color(0xFFD9E1D9),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color(0xFFD9E1D9),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: brightGreen,
          width: 1.5,
        ),
      ),
      errorStyle: const TextStyle(fontSize: 10),
    );
  }

  
Future<void> _login() async {
  if (!_formKey.currentState!.validate()) return;

  if (!_isRobotVerified) {
    _showMessage(
      'Verification required',
      "Please verify that you're not a robot.",
    );
    return;
  }

  setState(() => _isLoading = true);

  final result = await FryCountAuthService.login(
    _emailController.text.trim(),
    _passwordController.text,
  );

  if (!mounted) return;

  // STEP 1: Login credentials are correct; OTP is required.
  if (result == LoginStatus.otpRequired) {
    setState(() => _isLoading = false);

    final email = FryCountAuthService.pendingLoginEmail ??
        _emailController.text.trim();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => login_otp.LoginOtpVerificationScreen(email: email),
      ),
    );
    return;
  }

  // STEP 2: Handle direct login success.
  if (result == LoginStatus.success) {
    final account = FryCountAuthService.currentAccount;

    if (account == null) {
      setState(() => _isLoading = false);

      _showMessage(
        'Login Error',
        'Unable to retrieve account information.',
      );
      return;
    }

    if (account.isAdmin) {
      final isVerified =
          await FryCountAuthService.verifyAdminAccess();

      if (!mounted) return;

      if (!isVerified) {
        final errorMessage = FryCountAuthService.lastError;

        await FryCountAuthService.logout();

        if (!mounted) return;

        setState(() => _isLoading = false);

        _showMessage(
          'Admin Authorization Failed',
          errorMessage.isNotEmpty
              ? errorMessage
              : 'You are not authorized to access the Admin Dashboard.',
        );
        return;
      }
    }

    setState(() => _isLoading = false);

    final destination = account.isAdmin ? '/admin' : '/dashboard';

    Navigator.pushNamedAndRemoveUntil(
      context,
      destination,
      (route) => false,
      arguments: account.fullName,
    );
    return;
  }

  // STEP 3: Handle login errors.
  setState(() => _isLoading = false);

  String title = 'Login Error';

  if (result == LoginStatus.invalidCredentials) {
    title = 'Login failed';
  } else if (result == LoginStatus.locked) {
    title = 'Account temporarily locked';
  }

  _showMessage(
    title,
    FryCountAuthService.lastError.isNotEmpty
        ? FryCountAuthService.lastError
        : 'Unable to log in. Please try again.',
  );
}
void _forgotPassword() {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => const ForgotPasswordScreen(),
    ),
  );
}

  void _showMessage(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: deepTeal,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text(
                'OK',
                style: TextStyle(
                  color: brightGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
