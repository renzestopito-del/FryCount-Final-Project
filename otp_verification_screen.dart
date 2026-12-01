
import 'dart:async';

import 'package:flutter/material.dart';
import '../services/auth_service.dart';

const Color otpTeal = Color(0xFF244A40);
const Color otpMint = Color(0xFF70C58B);
const Color otpGreen = Color(0xFF287C3B);
const Color otpWhite = Color(0xFFF7FCF6);

class OtpVerificationScreen extends StatefulWidget {
  final String email;

  const OtpVerificationScreen({
    super.key,
    required this.email,
  });

  @override
  State<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState
    extends State<OtpVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  Timer? _timer;

  int _remainingSeconds = 30;
  bool _isVerifying = false;
  bool _isResending = false;
  bool _isVerified = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();

    setState(() {
      _remainingSeconds = 30;
    });

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (_remainingSeconds > 0) {
          setState(() {
            _remainingSeconds--;
          });
        } else {
          timer.cancel();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: otpTeal,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/pond_background.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) {
              return const ColoredBox(color: otpTeal);
            },
          ),
          Container(
            color: otpTeal.withValues(alpha: 0.30),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 430,
                  ),
                  child: _buildOtpCard(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: otpWhite.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.mark_email_read_rounded,
              color: otpGreen,
              size: 65,
            ),
            const SizedBox(height: 18),

            const Text(
              'Verify Your Email',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: otpTeal,
                fontSize: 25,
                fontWeight: FontWeight.w900,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'We sent a six-digit verification code to:',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF647166),
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              widget.email,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: otpGreen,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 25),

            TextFormField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              enabled: !_isVerifying && !_isVerified,
              style: const TextStyle(
                color: otpTeal,
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: 12,
              ),
              decoration: InputDecoration(
                hintText: '000000',
                hintStyle: const TextStyle(
                  color: Color(0xFFB5C1B7),
                  letterSpacing: 8,
                ),
                counterText: '',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 17,
                  horizontal: 15,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFFD9E1D9),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFFD9E1D9),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: otpGreen,
                    width: 1.7,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your verification code.';
                }

                if (!RegExp(r'^\d{6}$').hasMatch(value.trim())) {
                  return 'Enter a valid six-digit code.';
                }

                return null;
              },
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isVerifying || _isVerified
                    ? null
                    : _verifyOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: otpGreen,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      otpGreen.withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                  elevation: 0,
                ),
                child: _isVerifying
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Verify Email',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Did not receive the code?',
              style: TextStyle(
                color: Color(0xFF647166),
                fontSize: 12,
              ),
            ),

            const SizedBox(height: 5),

            TextButton(
              onPressed: _remainingSeconds == 0 &&
                      !_isResending &&
                      !_isVerified
                  ? _resendOtp
                  : null,
              child: _isResending
                  ? const Text('Sending code...')
                  : Text(
                      _remainingSeconds > 0
                          ? 'Resend code in ${_remainingSeconds}s'
                          : 'Resend Verification Code',
                      style: const TextStyle(
                        color: otpGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),

            const SizedBox(height: 8),

            TextButton.icon(
              onPressed: _isVerifying || _isVerified
                  ? null
                  : () {
                      Navigator.pop(context);
                    },
              icon: const Icon(
                Icons.arrow_back_rounded,
                size: 17,
              ),
              label: const Text('Back to Registration'),
              style: TextButton.styleFrom(
                foregroundColor: otpGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _verifyOtp() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isVerifying = true;
    });

    final result = await FryCountAuthService.verifyEmail(
      widget.email,
      _otpController.text.trim(),
    );

    if (!mounted) return;

    setState(() {
      _isVerifying = false;
    });

    if (result['success'] != true) {
      _showMessage(
        'Verification Failed',
        (result['message'] ?? 'Invalid verification code.')
            .toString(),
        success: false,
      );
      return;
    }

    _isVerified = true;

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: otpWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          icon: const Icon(
            Icons.check_circle_rounded,
            color: otpGreen,
            size: 55,
          ),
          title: const Text(
            'Email Verified!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: otpGreen,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: const Text(
            'Your email has been successfully verified. '
            'You can now log in to your FryCount account.',
            textAlign: TextAlign.center,
          ),
          actions: [
            Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: otpGreen,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Continue to Login'),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(
      context,
      '/login',
      (route) => false,
    );
  }

  Future<void> _resendOtp() async {
    setState(() {
      _isResending = true;
    });

    final result =
        await FryCountAuthService.resendRegistrationOtp(
      widget.email,
    );

    if (!mounted) return;

    setState(() {
      _isResending = false;
    });

    if (result['success'] == true) {
      _startCountdown();

      _showMessage(
        'New Code Sent',
        (result['message'] ??
                'A new verification code has been sent to your email.')
            .toString(),
        success: true,
      );
    } else {
      _showMessage(
        'Unable to Send Code',
        (result['message'] ?? 'Please try again later.')
            .toString(),
        success: false,
      );
    }
  }

  void _showMessage(
    String title,
    String message, {
    required bool success,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: otpWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: success ? otpGreen : Colors.red.shade700,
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
                  color: otpGreen,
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
