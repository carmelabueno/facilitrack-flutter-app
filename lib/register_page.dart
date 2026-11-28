import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_gate.dart';
import 'auth_helpers.dart';
import 'ui_kit.dart';
import 'user_profile.dart';
import 'validators.dart';

const _genderOptions = ['Male', 'Female', 'Other', 'Prefer not to say'];

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _birthdayController = TextEditingController();
  final _genderController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  DateTime? _birthday;
  String? _gender;
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _isLoading = false;
  String? _usernameError; // set when the username is already taken

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _birthdayController.dispose();
    _genderController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Select your birthday',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.darkGreen,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;
    setState(() {
      _birthday = picked;
      _birthdayController.text = formatDate(picked);
    });
    _formKey.currentState?.validate();
  }

  Future<void> _pickGender() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => _GenderDialog(initial: _gender),
    );

    if (picked == null) return;
    setState(() {
      _gender = picked;
      _genderController.text = picked;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _register() async {
    if (_isLoading) return; // prevent duplicate submissions

    setState(() => _usernameError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    AuthGate.registering.value = true;

    final auth = FirebaseAuth.instance;
    User? createdUser;
    var succeeded = false;

    try {
      // 1. Firebase Authentication rejects duplicate emails for us.
      final credential = await auth.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      createdUser = credential.user;
      if (createdUser == null) throw StateError('No user returned.');

      // 2. Profile + unique username in Firestore (no password stored).
      await UserService.createProfile(
        user: createdUser,
        fullName: _fullNameController.text,
        username: _usernameController.text,
        birthday: _birthday!,
        gender: _gender!,
      );

      try {
        await createdUser.updateDisplayName(_fullNameController.text.trim());
      } catch (_) {
        // Display name is a convenience only; the Firestore profile is the
        // source of truth.
      }

      // 3. Return to the login flow, as in the existing app.
      await auth.signOut();
      succeeded = true;
    } on UsernameTakenException {
      await _discardAccount(createdUser);
      if (!mounted) return;
      setState(() => _usernameError = 'That username is already taken.');
      _formKey.currentState?.validate();
    } on FirebaseAuthException catch (e) {
      await _discardAccount(createdUser);
      if (!mounted) return;
      _showMessage(authErrorMessage(e));

    } catch (e, stackTrace) {
      debugPrint('REGISTRATION ERROR: $e');
      debugPrint('ERROR TYPE: ${e.runtimeType}');
      debugPrint('STACK TRACE: $stackTrace');

      await _discardAccount(createdUser);

      if (!mounted) return;

      _showMessage(
        'Registration failed. Check the Debug Console.',
      );
    }
    finally {
      AuthGate.registering.value = false;

      if (mounted) {
        setState(() => _isLoading = false);
      }
    }

    if (succeeded && mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const RegistrationSuccessPage()),
      );
    }
  }

  /// Removes the just-created Auth account if the rest of registration failed.
  Future<void> _discardAccount(User? user) async {
    if (user == null) return;
    try {
      await user.delete();
    } catch (_) {
      await FirebaseAuth.instance.signOut();
    }
  }

  Widget _passwordToggle(bool hidden, VoidCallback onTap) {
    return IconButton(
      onPressed: onTap,
      tooltip: hidden ? 'Show password' : 'Hide password',
      icon: Icon(
        hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        color: AppColors.textSecondary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SoftBackground(
        child: Stack(
          children: [
            const LogoWatermark(
              centered: true,
              opacity: 0.035,
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 460,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // BACK BUTTON
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: AppColors.sageBorder,
                              ),
                            ),
                            child: IconButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => Navigator.pop(context),
                              tooltip: 'Back',
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                color: AppColors.darkGreen,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // LOGO
                        Center(
                          child: Image.asset(
                            'assets/icon/facilitrack_horizontal_transparent.png',
                            width: 215,
                            height: 82,
                            fit: BoxFit.contain,
                          ),
                        ),

                        const SizedBox(height: 10),

                        // HEADER LABEL
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8EEDC),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.sageBorder,
                              ),
                            ),
                            child: const Text(
                              'STUDENT REGISTRATION',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.1,
                                color: AppColors.darkGreen,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 13),

                        const Text(
                          'Create Your Account',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkGreen,
                            letterSpacing: -0.4,
                          ),
                        ),

                        const SizedBox(height: 7),

                        const Text(
                          'Join FaciliTrack and help us maintain a better campus.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 24),

                        // REGISTRATION FORM
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: formCardDecoration(),
                          child: Form(
                            key: _formKey,
                            autovalidateMode:
                            AutovalidateMode.onUserInteraction,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // SECTION HEADER
                                Row(
                                  children: [
                                    Container(
                                      height: 38,
                                      width: 38,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8EEDC),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                        color: AppColors.darkGreen,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Personal Information',
                                            style: TextStyle(
                                              color: AppColors.darkGreen,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'Enter your details below.',
                                            style: TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 22),

                                const FieldLabel('Full Name'),
                                TextFormField(
                                  controller: _fullNameController,
                                  enabled: !_isLoading,
                                  textCapitalization:
                                  TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  decoration: appInputDecoration(
                                    hint: 'Enter your full name',
                                    icon: Icons.person_outline_rounded,
                                  ),
                                  validator: Validators.fullName,
                                ),

                                const SizedBox(height: 16),

                                const FieldLabel('Username'),
                                TextFormField(
                                  controller: _usernameController,
                                  enabled: !_isLoading,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  onChanged: (_) {
                                    if (_usernameError != null) {
                                      setState(() => _usernameError = null);
                                    }
                                  },
                                  decoration: appInputDecoration(
                                    hint: 'Choose a username',
                                    icon: Icons.alternate_email_rounded,
                                  ),
                                  validator: (value) =>
                                  _usernameError ??
                                      Validators.username(value),
                                ),

                                const SizedBox(height: 16),

                                const FieldLabel('Birthday'),
                                TextFormField(
                                  controller: _birthdayController,
                                  enabled: !_isLoading,
                                  readOnly: true,
                                  onTap: _pickBirthday,
                                  decoration: appInputDecoration(
                                    hint: 'Select your birthday',
                                    icon: Icons.cake_outlined,
                                    suffix: const Icon(
                                      Icons.calendar_today_outlined,
                                      color: AppColors.textSecondary,
                                      size: 19,
                                    ),
                                  ),
                                  validator: (_) => _birthday == null
                                      ? 'Birthday is required.'
                                      : null,
                                ),

                                const SizedBox(height: 16),

                                const FieldLabel('Gender'),
                                TextFormField(
                                  controller: _genderController,
                                  enabled: !_isLoading,
                                  readOnly: true,
                                  onTap: _pickGender,
                                  decoration: appInputDecoration(
                                    hint: 'Select your gender',
                                    icon: Icons.wc_rounded,
                                    suffix: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  validator: (_) => _gender == null
                                      ? 'Please select your gender.'
                                      : null,
                                ),

                                const SizedBox(height: 22),

                                // ACCOUNT INFORMATION
                                Row(
                                  children: [
                                    Container(
                                      height: 38,
                                      width: 38,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF1D2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.lock_outline_rounded,
                                        color: AppColors.darkGreen,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Account Information',
                                            style: TextStyle(
                                              color: AppColors.darkGreen,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'Set up your login credentials.',
                                            style: TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 20),

                                const FieldLabel('Email Address'),
                                TextFormField(
                                  controller: _emailController,
                                  enabled: !_isLoading,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: appInputDecoration(
                                    hint: 'Enter your email',
                                    icon: Icons.email_outlined,
                                  ),
                                  validator: Validators.email,
                                ),

                                const SizedBox(height: 16),

                                const FieldLabel('Password'),
                                TextFormField(
                                  controller: _passwordController,
                                  enabled: !_isLoading,
                                  obscureText: _hidePassword,
                                  textInputAction: TextInputAction.next,
                                  decoration: appInputDecoration(
                                    hint: 'Create a password',
                                    icon: Icons.lock_outline_rounded,
                                    suffix: _passwordToggle(
                                      _hidePassword,
                                          () => setState(
                                            () => _hidePassword = !_hidePassword,
                                      ),
                                    ),
                                  ),
                                  validator: Validators.password,
                                ),

                                const SizedBox(height: 16),

                                const FieldLabel('Confirm Password'),
                                TextFormField(
                                  controller: _confirmController,
                                  enabled: !_isLoading,
                                  obscureText: _hideConfirm,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _register(),
                                  decoration: appInputDecoration(
                                    hint: 'Re-enter your password',
                                    icon: Icons.lock_outline_rounded,
                                    suffix: _passwordToggle(
                                      _hideConfirm,
                                          () => setState(
                                            () => _hideConfirm = !_hideConfirm,
                                      ),
                                    ),
                                  ),
                                  validator: (value) =>
                                      Validators.confirmPassword(
                                        value,
                                        _passwordController.text,
                                      ),
                                ),

                                const SizedBox(height: 26),

                                PrimaryButton(
                                  label: 'Create Account',
                                  loading: _isLoading,
                                  onPressed: _register,
                                ),

                                const SizedBox(height: 12),

                                const Text(
                                  'By creating an account, you can access '
                                      'FaciliTrack student reporting features.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // LOGIN LINK - RESPONSIVE TO PREVENT OVERFLOW
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 2,
                          children: [
                            const Text(
                              'Already have an account?',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            TextButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => Navigator.pop(context),
                              child: const Text(
                                'Log in',
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Select Gender" dialog with a Confirm button.
class _GenderDialog extends StatefulWidget {
  final String? initial;
  const _GenderDialog({this.initial});

  @override
  State<_GenderDialog> createState() => _GenderDialogState();
}

class _GenderDialogState extends State<_GenderDialog> {
  String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.ivory,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Select Gender',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            for (final option in _genderOptions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                onTap: () => setState(() => _selected = option),
                leading: Icon(
                  _selected == option
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: _selected == option
                      ? AppColors.darkGreen
                      : AppColors.placeholder,
                ),
                title: Text(option),
              ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Confirm',
              onPressed:
              _selected == null ? null : () => Navigator.pop(context, _selected),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown after a successful registration (user is signed out at this point).
class RegistrationSuccessPage extends StatelessWidget {
  const RegistrationSuccessPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SoftBackground(
          child: Stack(
            children: [
              // Subtle centered watermark; the main logo stays centered below.
              const LogoWatermark(
                centered: true,
                opacity: 0.025,
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 28,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: AppColors.sageBorder.withValues(alpha: 0.9),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.darkGreen.withValues(alpha: 0.08),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Main brand logo — centered horizontally.
                            Center(
                              child: Image.asset(
                                'assets/icon/facilitrack_horizontal_transparent.png',
                                width: 250,
                                height: 100,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8EEDC),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(
                                    color: AppColors.sageBorder,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.verified_rounded,
                                      color: AppColors.darkGreen,
                                      size: 15,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'ACCOUNT CREATED',
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Center(
                              child: Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF527B58),
                                      AppColors.darkGreen,
                                    ],
                                  ),
                                  border: Border.all(
                                    color: AppColors.gold,
                                    width: 4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.darkGreen.withValues(alpha: 0.18),
                                      blurRadius: 18,
                                      offset: const Offset(0, 7),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 48,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'Welcome to FaciliTrack!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 11),
                            const Text(
                              'Your account has been successfully created. '
                                  'You can now log in and start reporting '
                                  'campus facility issues.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 28),
                            PrimaryButton(
                              label: 'Go to Log In',
                              onPressed: () => Navigator.popUntil(
                                context,
                                    (route) => route.isFirst,
                              ),
                            ),
                            const SizedBox(height: 15),
                            const Text(
                              'Thank you for joining our campus community.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}