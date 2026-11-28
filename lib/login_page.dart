import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'admin_login_page.dart';
import 'auth_helpers.dart';
import 'forgot_password_page.dart';
import 'register_page.dart';
import 'ui_kit.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool hidePassword = true;

  int failedAttempts = 0;
  int cooldownSeconds = 0;
  Timer? cooldownTimer;

  void startCooldown() {
    cooldownTimer?.cancel();

    setState(() {
      cooldownSeconds = 30;
    });

    cooldownTimer = Timer.periodic(
      const Duration(seconds: 1),
          (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (cooldownSeconds <= 1) {
          timer.cancel();
          setState(() {
            cooldownSeconds = 0;
            failedAttempts = 0;
          });
        } else {
          setState(() {
            cooldownSeconds--;
          });
        }
      },
    );
  }

  // Converts a username into the email used by Firebase Authentication.
  // If the input already looks like an email, it is used directly.
  Future<String> resolveLoginEmail(String identifier) async {
    final value = identifier.trim();

    if (value.contains('@')) {
      return value;
    }

    final usernameDoc = await FirebaseFirestore.instance
        .collection('usernames')
        .doc(value.toLowerCase())
        .get();

    if (!usernameDoc.exists) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Username or password is incorrect.',
      );
    }

    final uid = usernameDoc.data()?['uid'] as String?;

    if (uid == null || uid.isEmpty) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Username or password is incorrect.',
      );
    }

    final profileDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();

    final email = profileDoc.data()?['email'] as String?;

    if (!profileDoc.exists || email == null || email.trim().isEmpty) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Username or password is incorrect.',
      );
    }

    return email.trim();
  }

  Future<void> login() async {
    if (isLoading || cooldownSeconds > 0) return;

    final identifier = emailController.text.trim();
    final password = passwordController.text;

    if (identifier.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your email/username and password.'),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

// Mark this login attempt as coming from Student Portal.
    AuthPortalSession.requestedPortal = AuthPortalSession.student;

    try {
      debugPrint('LOGIN: Resolving email or username');

      final email = await resolveLoginEmail(identifier);

      debugPrint('LOGIN: Attempting Firebase sign-in');

      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      debugPrint('LOGIN: SUCCESS');
      debugPrint('LOGIN UID: ${credential.user?.uid}');

      failedAttempts = 0;

      // AuthGate handles navigation to the dashboard.
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'too-many-requests') {
        startCooldown();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Too many attempts. Please wait before trying again.',
            ),
          ),
        );
        return;
      }

      final isCredentialError = {
        'invalid-credential',
        'wrong-password',
        'user-not-found',
        'invalid-email',
      }.contains(e.code);

      if (isCredentialError) {
        failedAttempts++;

        if (failedAttempts >= 5) {
          startCooldown();

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Too many failed attempts. Please wait 30 seconds.',
              ),
            ),
          );
        } else if (failedAttempts >= 4) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Invalid email/username or password. '
                    '${5 - failedAttempts} attempt(s) left before cooldown.',
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invalid email/username or password.'),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(authErrorMessage(e))),
        );
      }
    } on FirebaseException catch (e) {
      // Firestore lookup failures are not treated as incorrect passwords.
      debugPrint('LOGIN FIRESTORE ERROR: ${e.code} - ${e.message}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not look up your username. Check your connection '
                'and try again, or sign in using your email.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('LOGIN ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    cooldownTimer?.cancel();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const darkGreen = AppColors.darkGreen;
    const gold = AppColors.gold;
    const background = AppColors.background;

    return Scaffold(
      backgroundColor: background,
      body: Container(
        decoration: softBackgroundDecoration(),
        child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: 0.035,
                  child: Image.asset(
                    'assets/icon/facilitrack_main.png',
                    width: 280,
                    height: 280,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 30,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Admin Portal card
                      Align(
                        alignment: Alignment.centerRight,
                        child: Material(
                          color: AppColors.background.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              debugPrint('ADMIN PORTAL CLICKED');

                              AuthPortalSession.requestedPortal = AuthPortalSession.admin;

                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminLoginPage(),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.sageBorder,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.admin_panel_settings_outlined,
                                    color: AppColors.darkGreen,
                                    size: 19,
                                  ),
                                  SizedBox(width: 7),
                                  Text(
                                    'Admin Portal',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(width: 5),
                                  Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    color: AppColors.darkGreen,
                                    size: 11,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      Center(
                        child: Image.asset(
                          'assets/icon/facilitrack_horizontal_transparent.png',
                          width: 280,
                          height: 120,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Welcome Back!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Sign in to report and track campus facility issues.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Login form card
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.paleSage.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.sageBorder.withValues(alpha: 0.85),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FieldLabel('Email'),
                            TextField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration: appInputDecoration(
                                hint: 'Enter your email',
                                icon: Icons.person_outline,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const FieldLabel('Password'),
                            TextField(
                              controller: passwordController,
                              obscureText: hidePassword,
                              onSubmitted: (_) {
                                if (!isLoading) login();
                              },
                              decoration: appInputDecoration(
                                hint: 'Enter your password',
                                icon: Icons.lock_outline,
                                suffix: IconButton(
                                  onPressed: () {
                                    setState(() {
                                      hidePassword = !hidePassword;
                                    });
                                  },
                                  tooltip: hidePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  icon: Icon(
                                    hidePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: isLoading
                                    ? null
                                    : () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          ForgotPasswordPage(
                                            initialEmail:
                                            emailController.text.trim(),
                                          ),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    color: AppColors.brand,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 54,
                              child: ElevatedButton(
                                onPressed:
                                (isLoading || cooldownSeconds > 0)
                                    ? null
                                    : login,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: darkGreen,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                  darkGreen.withValues(alpha: 0.6),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.button),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                    : cooldownSeconds > 0
                                    ? Text(
                                  'Try again in ${cooldownSeconds}s',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                                    : const Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Sign In',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Row(
                              children: [
                                Expanded(child: Divider()),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    'OR',
                                    style: TextStyle(
                                      color: AppColors.placeholder,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider()),
                              ],
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              height: 54,
                              child: OutlinedButton(
                                onPressed: isLoading
                                    ? null
                                    : () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                      const RegisterPage(),
                                    ),
                                  );
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: darkGreen,
                                  backgroundColor: AppColors.ivory,
                                  side: const BorderSide(
                                    color: AppColors.brand,
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.button),
                                  ),
                                ),
                                child: const Text(
                                  'Create an Account',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: darkGreen,
                            size: 16,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Campus reporting made simple.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: gold,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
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
