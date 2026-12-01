
import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class LoginOtpVerificationScreen extends StatefulWidget {
  final String email;

  const LoginOtpVerificationScreen({
    super.key,
    required this.email,
  });

  @override
  State<LoginOtpVerificationScreen> createState() =>
      _LoginOtpVerificationScreenState();
}

class _LoginOtpVerificationScreenState
    extends State<LoginOtpVerificationScreen> {
  final TextEditingController _otpController = TextEditingController();
  bool _isLoading = false;

  static const Color deepTeal = Color(0xFF064E46);
  static const Color mintGreen = Color(0xFFE7F5EF);
  static const Color brightGreen = Color(0xFF16845B);

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      _showMessage('Please enter the 6-digit verification code.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final success = await FryCountAuthService.verifyLoginOtp(
        widget.email,
        otp,
      );

      if (!mounted) return;

     if (!success) {
  final errorMessage = FryCountAuthService.lastError;

  _showMessage(
    errorMessage.isNotEmpty
        ? errorMessage
        : 'Invalid or expired verification code.',
  );
  return;
}

      final account = FryCountAuthService.currentAccount;

      if (account == null) {
        _showMessage('Unable to load your account. Please log in again.');
        return;
      }

      if (account.role.toLowerCase() == 'admin') {
        final hasAdminAccess =
            await FryCountAuthService.verifyAdminAccess();

        if (!mounted) return;

        if (!hasAdminAccess) {
          await FryCountAuthService.logout();
          if (!mounted) return;
          _showMessage('Admin access verification failed.');
          return;
        }
      }

      Navigator.pushNamedAndRemoveUntil(
        context,
        account.role.toLowerCase() == 'admin'
            ? '/admin'
            : '/dashboard',
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        _showMessage('Verification failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: mintGreen,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Card(
              elevation: 5,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.mark_email_read_outlined,
                      size: 65,
                      color: brightGreen,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Login Verification',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: deepTeal,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Enter the 6-digit verification code sent to:',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.email,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: brightGreen,
                      ),
                    ),
                    const SizedBox(height: 25),
                    TextField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 25,
                        letterSpacing: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '------',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: brightGreen,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _verifyOtp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: brightGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'VERIFY & LOGIN',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'The code expires after 3 minutes and can only be used once.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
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
