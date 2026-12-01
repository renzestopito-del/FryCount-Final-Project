
import 'package:flutter/material.dart';
import '../services/auth_service.dart';

const Color _deepTeal = Color(0xFF244A40);
const Color _brightGreen = Color(0xFF287C3B);
const Color _creamWhite = Color(0xFFF7FCF6);

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends State<ForgotPasswordScreen> {
  final _username = TextEditingController();
  final _captcha = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  final Map<int, TextEditingController> _answers = {};

  int _step = 0;
  bool _loading = false;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;

  String _challengeToken = '';
  String _resetToken = '';
  String _captchaQuestion = '';
  String _message = '';

  List<Map<String, dynamic>> _questions = [];

  @override
  void dispose() {
    _username.dispose();
    _captcha.dispose();
    _otp.dispose();
    _password.dispose();
    _confirmPassword.dispose();

    for (final controller in _answers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  Future<void> _runRequest(
    Future<Map<String, dynamic>> Function() request,
    void Function(Map<String, dynamic>) onSuccess,
  ) async {
    if (_loading) return;

    setState(() {
      _loading = true;
      _message = '';
    });

    try {
      final result = await request();

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          onSuccess(result);
        });
      } else {
        setState(() {
          _message = (result['message'] ??
                  'Request failed. Please try again.')
              .toString();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = 'Something went wrong. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _generateCaptcha() async {
    if (_username.text.trim().isEmpty) {
      setState(() {
        _message = 'Please enter your username.';
      });
      return;
    }

    await _runRequest(
      () => FryCountAuthService.generateForgotPasswordCaptcha(
        _username.text.trim(),
      ),
      (result) {
        _challengeToken =
            result['challenge_token'].toString();
        _captchaQuestion =
            result['captcha_question'].toString();
        _captcha.clear();
        _step = 0;
      },
    );
  }

  Future<void> _verifyCaptcha() async {
    await _runRequest(
      () => FryCountAuthService.verifyForgotPasswordCaptcha(
        challengeToken: _challengeToken,
        username: _username.text.trim(),
        captchaAnswer: _captcha.text.trim(),
      ),
      (result) {
        final items = result['security_questions'] as List;

        _questions = items
            .map((item) => Map<String, dynamic>.from(item))
            .toList();

        for (final controller in _answers.values) {
          controller.dispose();
        }
        _answers.clear();

        for (final question in _questions) {
          final id = int.parse(
            question['question_id'].toString(),
          );
          _answers[id] = TextEditingController();
        }

        _step = 1;
      },
    );
  }

  Future<void> _verifySecurityQuestions() async {
    final submitted = <Map<String, dynamic>>[];

    for (final question in _questions) {
      final id = int.parse(
        question['question_id'].toString(),
      );
      final answer = _answers[id]?.text.trim() ?? '';

      if (answer.isEmpty) {
        setState(() {
          _message = 'Please answer all security questions.';
        });
        return;
      }

      submitted.add({
        'question_id': id,
        'answer': answer,
      });
    }

    await _runRequest(
      () => FryCountAuthService.verifyForgotPasswordSecurity(
        challengeToken: _challengeToken,
        answers: submitted,
      ),
      (result) {
        _resetToken = result['reset_token'].toString();
        _step = 2;
      },
    );
  }

  Future<void> _requestOtp() async {
    await _runRequest(
      () => FryCountAuthService.requestForgotPasswordOtp(
        _resetToken,
      ),
      (_) {
        _step = 2;
      },
    );
  }

  Future<void> _verifyOtp() async {
    await _runRequest(
      () => FryCountAuthService.verifyForgotPasswordOtp(
        resetToken: _resetToken,
        otp: _otp.text.trim(),
      ),
      (_) {
        _step = 3;
      },
    );
  }

  Future<void> _resetPassword() async {
    final password = _password.text;
    final confirmation = _confirmPassword.text;

    if (password != confirmation) {
      setState(() {
        _message = 'Passwords do not match.';
      });
      return;
    }

    if (password.length < 8 ||
        password.length > 64 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      setState(() {
        _message =
            'Use 8-64 characters with uppercase, lowercase, '
            'number, and special character.';
      });
      return;
    }

    await _runRequest(
      () => FryCountAuthService.resetForgotPassword(
        resetToken: _resetToken,
        newPassword: password,
      ),
      (_) {
        _step = 4;
      },
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscure = false,
    Widget? suffix,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _deepTeal,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          autocorrect: false,
          enableSuggestions: !obscure,
          decoration: InputDecoration(
            hintText: hint ?? 'Enter $label',
            filled: true,
            fillColor: Colors.white,
            suffixIcon: suffix,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFD8E5D9),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionButton(
    String label,
    VoidCallback action,
  ) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _loading ? null : action,
        style: ElevatedButton.styleFrom(
          backgroundColor: _brightGreen,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: _loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }

  Widget _buildContent() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field(
              label: 'Username',
              controller: _username,
            ),
            const SizedBox(height: 16),
            _actionButton(
              'Generate CAPTCHA',
              _generateCaptcha,
            ),
            if (_captchaQuestion.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                _captchaQuestion,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: _deepTeal,
                ),
              ),
              const SizedBox(height: 10),
              _field(
                label: 'CAPTCHA Answer',
                controller: _captcha,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              _actionButton(
                'Verify CAPTCHA',
                _verifyCaptcha,
              ),
            ],
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Answer your three registered security questions.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            ..._questions.map((question) {
              final id = int.parse(
                question['question_id'].toString(),
              );

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _field(
                  label: question['question_text']?.toString() ?? 'Security Question',
                  controller: _answers[id]!,
                ),
              );
            }),
            _actionButton(
              'Verify Security Answers',
              _verifySecurityQuestions,
            ),
          ],
        );

      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'A 6-digit verification code will be sent '
              'to your registered email address.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            _actionButton(
              'Send Recovery OTP',
              _requestOtp,
            ),
            const SizedBox(height: 16),
            _field(
              label: 'Email OTP',
              controller: _otp,
              hint: 'Enter 6-digit OTP',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _actionButton(
              'Verify OTP',
              _verifyOtp,
            ),
          ],
        );

      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field(
              label: 'New Password',
              controller: _password,
              obscure: _hidePassword,
              suffix: IconButton(
                onPressed: () => setState(
                  () => _hidePassword = !_hidePassword,
                ),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
              ),
            ),
            const SizedBox(height: 14),
            _field(
              label: 'Confirm New Password',
              controller: _confirmPassword,
              obscure: _hideConfirmPassword,
              suffix: IconButton(
                onPressed: () => setState(
                  () => _hideConfirmPassword =
                      !_hideConfirmPassword,
                ),
                icon: Icon(
                  _hideConfirmPassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Password must have uppercase, lowercase, '
              'number, and special character (8-64 characters).',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            _actionButton(
              'Reset Password',
              _resetPassword,
            ),
          ],
        );

      default:
        return Column(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: _brightGreen,
              size: 64,
            ),
            const SizedBox(height: 14),
            const Text(
              'Password Reset Successful!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: _deepTeal,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Your password has been updated. '
              'You can now return to login.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            _actionButton(
              'Back to Login',
              () => Navigator.pop(context),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Account Recovery',
      'Security Questions',
      'Email Verification',
      'Create New Password',
      'Completed',
    ];

    return Scaffold(
      backgroundColor: _deepTeal,
      appBar: AppBar(
        backgroundColor: _deepTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('FryCount'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: _creamWhite,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titles[_step],
                      style: const TextStyle(
                        color: _deepTeal,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Step ${_step + 1} of 5',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_message.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEEEE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _message,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    _buildContent(),
                    if (_step < 4) ...[
                      const SizedBox(height: 18),
                      Center(
                        child: TextButton(
                          onPressed: _loading
                              ? null
                              : () => Navigator.pop(context),
                          child: const Text(
                            'Back to Login',
                            style: TextStyle(
                              color: _brightGreen,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
