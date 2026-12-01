
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'otp_verification_screen.dart';

const Color registerTeal = Color(0xFF244A40);
const Color registerMint = Color(0xFF70C58B);
const Color registerGreen = Color(0xFF287C3B);
const Color registerWhite = Color(0xFFF7FCF6);

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _middleNameController = TextEditingController();
  final _familyNameController = TextEditingController();
  final _nameExtensionController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _positionOtherController = TextEditingController();

  final Set<String> _selectedPositionRoles = {};

  final _answer1Controller = TextEditingController();
  final _answer2Controller = TextEditingController();
  final _answer3Controller = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isLoading = false;
  bool _isLoadingQuestions = true;
  bool _privacyConsent = false;

  DateTime? _birthdate;
  List<Map<String, dynamic>> _securityQuestions = [];
  int? _question1Id;
  int? _question2Id;
  int? _question3Id;
  String? _questionLoadError;

  @override
  void initState() {
    super.initState();
    _loadSecurityQuestions();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleNameController.dispose();
    _familyNameController.dispose();
    _nameExtensionController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _answer1Controller.dispose();
    _answer2Controller.dispose();
    _answer3Controller.dispose();
    _positionOtherController.dispose();
    super.dispose();
  }

  Future<void> _loadSecurityQuestions() async {
    if (mounted) {
      setState(() {
        _isLoadingQuestions = true;
        _questionLoadError = null;
      });
    }

    final questions = await FryCountAuthService.getSecurityQuestions();
    if (!mounted) return;

    setState(() {
      _securityQuestions = questions;
      _isLoadingQuestions = false;

      if (questions.isEmpty) {
        _questionLoadError = FryCountAuthService.lastError.isNotEmpty
            ? FryCountAuthService.lastError
            : 'No security questions are currently available.';
      }
    });
  }

  int? _calculateAge(DateTime birthdate) {
    final today = DateTime.now();
    var age = today.year - birthdate.year;

    if (today.month < birthdate.month ||
        (today.month == birthdate.month && today.day < birthdate.day)) {
      age--;
    }

    return age;
  }

  String _formatDate(DateTime date) {
    return '${date.month.toString().padLeft(2, '0')}/'
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.year.toString().padLeft(4, '0')}';
  }

  Future<void> _selectBirthdate() async {
    final now = DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: _birthdate ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Select your birthdate',
    );

    if (picked != null && mounted) {
      setState(() => _birthdate = picked);
    }
  }

  List<DropdownMenuItem<int>> _questionItems(
    int? currentId,
    int? other1,
    int? other2,
  ) {
    return _securityQuestions
        .where((question) {
          final id = int.tryParse('${question['id']}');

          return id != null &&
              (id == currentId || (id != other1 && id != other2));
        })
        .map((question) {
          final id = int.parse('${question['id']}');

          return DropdownMenuItem<int>(
            value: id,
            child: Text(
              question['question_text'].toString(),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          );
        })
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: registerTeal,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 650;

          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/pond_background.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const ColoredBox(color: registerTeal),
              ),
              Container(
                color: registerTeal.withValues(alpha: 0.25),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(mobile ? 16 : 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: _buildRegisterCard(mobile),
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

  Widget _buildRegisterCard(bool mobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 20 : 28,
        vertical: mobile ? 22 : 28,
      ),
      decoration: BoxDecoration(
        color: registerWhite.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFE2EEE3),
          width: 1,
        ),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.set_meal_rounded,
                  color: registerGreen,
                  size: 27,
                ),
                SizedBox(width: 8),
                Text(
                  'FryCount',
                  style: TextStyle(
                    color: registerGreen,
                    fontSize: 25,
                    letterSpacing: -0.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Center(
              child: Icon(
                Icons.person_add_alt_1_rounded,
                color: registerGreen,
                size: 48,
              ),
            ),

            const SizedBox(height: 10),

            const Center(
              child: Text(
                'Create an account',
                style: TextStyle(
                  color: registerTeal,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),

            const SizedBox(height: 5),

            const Center(
              child: Text(
                'Register to get started with FryCount.',
                style: TextStyle(
                  color: Color(0xFF647166),
                  fontSize: 12,
                ),
              ),
            ),

            const SizedBox(height: 20),

            _sectionTitle('Personal Information'),
            const SizedBox(height: 12),

            _fieldLabel('First Name *'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _firstNameController,
              hint: 'Enter your first name',
              icon: Icons.person_outline_rounded,
              validator: _requiredValidator('First name'),
            ),

            const SizedBox(height: 12),

            _fieldLabel('Middle Name (Optional)'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _middleNameController,
              hint: 'Enter your middle name',
              icon: Icons.person_outline_rounded,
            ),

            const SizedBox(height: 12),

            _fieldLabel('Family Name *'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _familyNameController,
              hint: 'Enter your family name',
              icon: Icons.person_outline_rounded,
              validator: _requiredValidator('Family name'),
            ),

            const SizedBox(height: 12),

            _fieldLabel('Name Extension (Optional)'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _nameExtensionController,
              hint: 'e.g., Jr., Sr., III',
              icon: Icons.badge_outlined,
            ),

            const SizedBox(height: 12),

            _fieldLabel('Birthdate *'),
            const SizedBox(height: 5),

            InkWell(
              onTap: _isLoading ? null : _selectBirthdate,
              borderRadius: BorderRadius.circular(10),
              child: InputDecorator(
                decoration: _inputDecoration(
                  hint: 'Select your birthdate',
                  icon: Icons.calendar_month_outlined,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _birthdate == null
                            ? 'MM/DD/YYYY'
                            : _formatDate(_birthdate!),
                        style: TextStyle(
                          color: _birthdate == null
                              ? const Color(0xFF9AA69C)
                              : const Color(0xFF34483A),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: Color(0xFF68766B),
                      size: 17,
                    ),
                  ],
                ),
              ),
            ),

            if (_birthdate != null) ...[
              const SizedBox(height: 5),
              Text(
                'Age: ${_calculateAge(_birthdate!)} years old',
                style: const TextStyle(
                  color: registerGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 20),

_sectionTitle('Position / Role'),
const SizedBox(height: 5),

const Text(
  'Select your current position or role. You may select more than one.',
  style: TextStyle(
    color: Color(0xFF647166),
    fontSize: 11,
  ),
),

const SizedBox(height: 8),

...[
  'Fish Farmer',
  'Hatchery Personnel',
  'Fisheries',
  'Other',
].map((role) {
  return CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    controlAffinity: ListTileControlAffinity.leading,
    activeColor: registerGreen,
    title: Text(
      role,
      style: const TextStyle(
        color: Color(0xFF34483A),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
    value: _selectedPositionRoles.contains(role),
    onChanged: _isLoading
        ? null
        : (selected) {
            setState(() {
              if (selected == true) {
                _selectedPositionRoles.add(role);
              } else {
                _selectedPositionRoles.remove(role);

                if (role == 'Other') {
                  _positionOtherController.clear();
                }
              }
            });
          },
  );
}),

if (_selectedPositionRoles.contains('Other')) ...[
  const SizedBox(height: 5),
  _fieldLabel('Please specify your position *'),
  const SizedBox(height: 5),
  _buildTextField(
    controller: _positionOtherController,
    hint: 'Enter your other position',
    icon: Icons.edit_note_rounded,
    validator: (value) {
      if (_selectedPositionRoles.contains('Other') &&
          (value == null || value.trim().isEmpty)) {
        return 'Please specify your position.';
      }

      return null;
    },
  ),
],

            const SizedBox(height: 20),

            _sectionTitle('Account Information'),
            const SizedBox(height: 12),

            _fieldLabel('Email *'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _emailController,
              hint: 'Enter your email address',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null ||
                    !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(value.trim())) {
                  return 'Please enter a valid email address.';
                }
                return null;
              },
            ),

            const SizedBox(height: 12),

            _fieldLabel('Username *'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _usernameController,
              hint: '6-20 letters, numbers, or underscores',
              icon: Icons.alternate_email_rounded,
              validator: (value) {
                if (value == null ||
                    !RegExp(r'^[A-Za-z0-9_]{6,20}$')
                        .hasMatch(value.trim())) {
                  return 'Username must be 6-20 characters (letters, numbers, underscore).';
                }
                return null;
              },
            ),

            const SizedBox(height: 12),

            _fieldLabel('Password *'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _passwordController,
              hint: 'Create a strong password',
              icon: Icons.lock_outline_rounded,
              obscureText: _hidePassword,
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _hidePassword = !_hidePassword);
                },
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 19,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter a password.';
                }

                if (value.length < 8 || value.length > 64) {
                  return 'Password must be 8-64 characters.';
                }

                if (!RegExp(r'[A-Z]').hasMatch(value) ||
                    !RegExp(r'[a-z]').hasMatch(value) ||
                    !RegExp(r'[0-9]').hasMatch(value) ||
                    !RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
                  return 'Include uppercase, lowercase, number, and symbol.';
                }

                return null;
              },
            ),

            const SizedBox(height: 12),

            _fieldLabel('Re-enter Password *'),
            const SizedBox(height: 5),
            _buildTextField(
              controller: _confirmPasswordController,
              hint: 'Re-enter your password',
              icon: Icons.lock_outline_rounded,
              obscureText: _hideConfirmPassword,
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _hideConfirmPassword = !_hideConfirmPassword;
                  });
                },
                icon: Icon(
                  _hideConfirmPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 19,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please confirm your password.';
                }

                if (value != _passwordController.text) {
                  return 'Passwords do not match.';
                }

                return null;
              },
            ),

            const SizedBox(height: 20),

            _sectionTitle('Security Questions'),
            const SizedBox(height: 5),

            const Text(
              'Choose three different questions. Your answers will help verify your identity if you need account recovery.',
              style: TextStyle(
                color: Color(0xFF647166),
                fontSize: 11,
                height: 1.4,
              ),
            ),

            const SizedBox(height: 12),

            if (_isLoadingQuestions)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: CircularProgressIndicator(
                    color: registerGreen,
                  ),
                ),
              )
            else if (_securityQuestions.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E8),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFE8C7A8),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _questionLoadError ??
                          'Unable to load security questions.',
                      style: const TextStyle(
                        color: Color(0xFF8A4B18),
                        fontSize: 11,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed:
                            _isLoading ? null : _loadSecurityQuestions,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Retry'),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              _fieldLabel('Security Question 1 *'),
              const SizedBox(height: 5),
              _buildQuestionDropdown(
                value: _question1Id,
                items: _questionItems(
                  _question1Id,
                  _question2Id,
                  _question3Id,
                ),
                onChanged: (value) {
                  setState(() => _question1Id = value);
                },
              ),

              const SizedBox(height: 8),

              _buildTextField(
                controller: _answer1Controller,
                hint: 'Enter your answer',
                icon: Icons.key_outlined,
                validator: _requiredValidator('Answer 1'),
              ),

              const SizedBox(height: 12),

              _fieldLabel('Security Question 2 *'),
              const SizedBox(height: 5),
              _buildQuestionDropdown(
                value: _question2Id,
                items: _questionItems(
                  _question2Id,
                  _question1Id,
                  _question3Id,
                ),
                onChanged: (value) {
                  setState(() => _question2Id = value);
                },
              ),

              const SizedBox(height: 8),

              _buildTextField(
                controller: _answer2Controller,
                hint: 'Enter your answer',
                icon: Icons.key_outlined,
                validator: _requiredValidator('Answer 2'),
              ),

              const SizedBox(height: 12),

              _fieldLabel('Security Question 3 *'),
              const SizedBox(height: 5),
              _buildQuestionDropdown(
                value: _question3Id,
                items: _questionItems(
                  _question3Id,
                  _question1Id,
                  _question2Id,
                ),
                onChanged: (value) {
                  setState(() => _question3Id = value);
                },
              ),

              const SizedBox(height: 8),

              _buildTextField(
                controller: _answer3Controller,
                hint: 'Enter your answer',
                icon: Icons.key_outlined,
                validator: _requiredValidator('Answer 3'),
              ),
            ],

            const SizedBox(height: 16),

            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _privacyConsent,
              activeColor: registerGreen,
              onChanged: _isLoading
                  ? null
                  : (value) {
                      setState(() {
                        _privacyConsent = value ?? false;
                      });
                    },
              title: const Text(
                'I have read and agree to the Privacy Policy and consent to the collection and processing of my information.',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF45564A),
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: (_isLoading ||
                        _isLoadingQuestions ||
                        _securityQuestions.isEmpty)
                    ? null
                    : _register,
                style: ElevatedButton.styleFrom(
                  backgroundColor: registerGreen,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      registerGreen.withValues(alpha: 0.45),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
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
                        'Create Account',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 14),

            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Already have an account? ',
                    style: TextStyle(
                      color: Color(0xFF647166),
                      fontSize: 11,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pushNamed(context, '/login');
                    },
                    child: const Text(
                      'Log in',
                      style: TextStyle(
                        color: registerGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Center(
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/',
                    (route) => false,
                  );
                },
                icon: const Icon(Icons.home_outlined, size: 15),
                label: const Text(
                  'Back to Home',
                  style: TextStyle(fontSize: 11),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: registerGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFD8EFD4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF183D2A),
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  String? Function(String?) _requiredValidator(String label) {
    return (value) {
      if (value == null || value.trim().isEmpty) {
        return '$label is required.';
      }
      return null;
    };
  }

  Widget _buildQuestionDropdown({
    required int? value,
    required List<DropdownMenuItem<int>> items,
    required ValueChanged<int?> onChanged,
  }) {
    return DropdownButtonFormField<int>(
      value: value,
      isExpanded: true,
      decoration: _inputDecoration(
        hint: 'Select a security question',
        icon: Icons.help_outline_rounded,
      ),
      items: items,
      onChanged: _isLoading ? null : onChanged,
      validator: (selected) =>
          selected == null ? 'Please select a security question.' : null,
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: Color(0xFF263B2D),
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF9AA69C),
        fontSize: 13,
      ),
      prefixIcon: Icon(
        icon,
        color: const Color(0xFF68766B),
        size: 19,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color(0xFFC9D4CB),
          width: 1.1,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color(0xFFC9D4CB),
          width: 1.1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: registerGreen,
          width: 1.5,
        ),
      ),
      errorStyle: const TextStyle(fontSize: 10),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      enabled: !_isLoading,
      decoration: _inputDecoration(
        hint: hint,
        icon: icon,
        suffixIcon: suffixIcon,
      ),
    );
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedPositionRoles.isEmpty) {
  _showMessage(
    'Position / Role Required',
    'Please select at least one position or role.',
    success: false,
  );
  return;
}

    if (_birthdate == null) {
      _showMessage(
        'Birthdate Required',
        'Please select your birthdate.',
        success: false,
      );
      return;
    }

    if (_calculateAge(_birthdate!)! < 1) {
      _showMessage(
        'Invalid Birthdate',
        'Please enter a valid birthdate.',
        success: false,
      );
      return;
    }

    if (_question1Id == null ||
        _question2Id == null ||
        _question3Id == null) {
      _showMessage(
        'Security Questions Required',
        'Please select three different security questions.',
        success: false,
      );
      return;
    }

    if (!_privacyConsent) {
      _showMessage(
        'Privacy Consent Required',
        'Please read and accept the Privacy Policy before creating your account.',
        success: false,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    final email = _emailController.text.trim().toLowerCase();

    try {
      final result = await FryCountAuthService.register(
        firstName: _firstNameController.text.trim(),
        middleName: _middleNameController.text.trim().isEmpty
            ? null
            : _middleNameController.text.trim(),
        familyName: _familyNameController.text.trim(),
        nameExtension: _nameExtensionController.text.trim().isEmpty
            ? null
            : _nameExtensionController.text.trim(),
        birthdate: _birthdate!,
        positionRoles: [
  'Fish Farmer',
  'Hatchery Personnel',
  'Fisheries',
  'Other',
].where((role) => _selectedPositionRoles.contains(role)).toList(),

positionOther: _selectedPositionRoles.contains('Other')
    ? _positionOtherController.text.trim()
    : null,
      
        email: email,
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        privacyConsent: _privacyConsent,
        securityQuestion1Id: _question1Id!,
        securityAnswer1: _answer1Controller.text.trim(),
        securityQuestion2Id: _question2Id!,
        securityAnswer2: _answer2Controller.text.trim(),
        securityQuestion3Id: _question3Id!,
        securityAnswer3: _answer3Controller.text.trim(),
      );

      if (!mounted) return;

      setState(() => _isLoading = false);

      if (result['success'] != true) {
        _showMessage(
          'Registration Failed',
          (result['message'] ?? 'Unable to register.').toString(),
          success: false,
        );
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => OtpVerificationScreen(email: email),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      _showMessage(
        'Registration Error',
        e.toString(),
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
          backgroundColor: registerWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: success ? registerGreen : Colors.red.shade700,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'OK',
                style: TextStyle(
                  color: registerGreen,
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
