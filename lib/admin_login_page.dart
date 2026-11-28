import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'login_page.dart';
import 'auth_helpers.dart';
import 'ui_kit.dart';

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool hidePassword = true;
  bool accessDenied = false;

  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Please enter your email and password.');
      return;
    }

    setState(() => isLoading = true);
    // Mark this login attempt as coming from Admin Portal.
    AuthPortalSession.requestedPortal = AuthPortalSession.admin;

    try {
      // Authenticate using the existing Firebase Authentication account.
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw Exception('Unable to verify your account.');
      }

      // Check the user's actual role in Firestore.
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final role = (profile.data()?['role'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      final isAuthorizedAdmin =
          role == 'technical_admin' ||
              role == 'facilities_admin';

      if (!isAuthorizedAdmin) {
        await FirebaseAuth.instance.signOut();

        if (!mounted) return;

        setState(() {
          accessDenied = true;
        });

        return;
      }

      if (!mounted) return;

      // AuthGate will automatically open the correct admin dashboard.
      // Return to the root route so the AuthGate can display it.
      Navigator.of(context).popUntil((route) => route.isFirst);

    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Incorrect email or password.';
          break;
        case 'too-many-requests':
          message = 'Too many attempts. Please try again later.';
          break;
        case 'network-request-failed':
          message = 'Network error. Please check your connection.';
          break;
        default:
          message = 'Unable to sign in. Please try again.';
      }

      if (mounted) _showMessage(message);

    } catch (e) {
      // If the profile cannot be verified, do not keep the account signed in.
      if (FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
      }

      if (mounted) {
        _showMessage(
          'Unable to verify your admin account. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      _showMessage('Enter your email address first.');
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
      );

      if (mounted) {
        _showMessage('Password reset instructions have been sent.');
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'invalid-email') {
        _showMessage('Please enter a valid email address.');
      } else {
        _showMessage('Unable to send the password reset email.');
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void openStudentPortal() {
    AuthPortalSession.requestedPortal = AuthPortalSession.student;

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const LoginPage(),
        ),
      );
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (accessDenied) {
      return const PortalAccessDeniedCard();
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: softBackgroundDecoration(),
        child: Stack(
          children: [
            const LogoWatermark(
              centered: true,
              opacity: 0.035,
            ),

            SafeArea(
              child: Column(
                children: [
                  // Portal switch at the upper-right.
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Material(
                        color: AppColors.background.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: openStudentPortal,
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
                                  Icons.school_outlined,
                                  color: AppColors.darkGreen,
                                  size: 19,
                                ),
                                SizedBox(width: 7),
                                Text(
                                  'Student Portal',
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
                  ),

                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          22, 10, 22, 30,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 460,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // FaciliTrack logo.
                              Center(
                                child: Image.asset(
                                  'assets/icon/facilitrack_horizontal_transparent.png',
                                  width: 270,
                                  height: 105,
                                  fit: BoxFit.contain,
                                ),
                              ),

                              const SizedBox(height: 14),

                              const Text(
                                'Campus operations, connected.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.forest,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),

                              const SizedBox(height: 10),

                              const Text(
                                'Turn campus concerns into clear, accountable action.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 14,
                                  height: 1.6,
                                ),
                              ),

                              const SizedBox(height: 8),

                              const Text(
                                'A unified workspace for school personnel to review, assign, and resolve facility reports.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.6,
                                ),
                              ),

                              const SizedBox(height: 12),

                              const Text(
                                'COLEGIO DE LA CIUDAD DE TAYABAS · FACILITIES OFFICE',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.brand,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                ),
                              ),

                              const SizedBox(height: 28),

                              // Login card.
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: AppColors.paleSage.withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: AppColors.sageBorder.withValues(alpha: 0.85),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.paleSage,
                                          borderRadius:
                                          BorderRadius.circular(30),
                                        ),
                                        child: const Text(
                                          'PERSONNEL ACCESS',
                                          style: TextStyle(
                                            color: AppColors.forest,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 17),

                                    const Center(
                                      child: Text(
                                        'Admin sign in',
                                        style: TextStyle(
                                          color: AppColors.forest,
                                          fontSize: 23,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 7),

                                    const Center(
                                      child: Text(
                                        'Enter your authorized FaciliTrack credentials.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                          height: 1.5,
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 25),

                                    const FieldLabel('Email Address'),

                                    TextField(
                                      controller: emailController,
                                      keyboardType:
                                      TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autocorrect: false,
                                      decoration: appInputDecoration(
                                        hint: 'Enter your email address',
                                        icon: Icons.email_outlined,
                                      ),
                                    ),

                                    const SizedBox(height: 18),

                                    const FieldLabel('Password'),

                                    TextField(
                                      controller: passwordController,
                                      obscureText: hidePassword,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) {
                                        if (!isLoading) login();
                                      },
                                      decoration: appInputDecoration(
                                        hint: 'Enter your password',
                                        icon: Icons.lock_outline_rounded,
                                        suffix: IconButton(
                                          onPressed: () {
                                            setState(() {
                                              hidePassword = !hidePassword;
                                            });
                                          },
                                          icon: Icon(
                                            hidePassword
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 8),

                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed:
                                        isLoading ? null : resetPassword,
                                        child: const Text(
                                          'Forgot Password?',
                                          style: TextStyle(
                                            color: AppColors.brand,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    PrimaryButton(
                                      label: 'Sign in to Dashboard',
                                      onPressed: login,
                                      loading: isLoading,
                                      trailingIcon:
                                      Icons.arrow_forward_rounded,
                                    ),

                                    const SizedBox(height: 19),

                                    const Row(
                                      children: [
                                        Expanded(
                                          child: Divider(
                                            color: AppColors.sageBorder,
                                          ),
                                        ),
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            'AUTHORIZED ACCESS',
                                            style: TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.7,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Divider(
                                            color: AppColors.sageBorder,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 18),

                              const Text(
                                'Authorized school personnel only. Activity may be logged.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),

                              const SizedBox(height: 12),

                              const Text(
                                'Campus reporting made simple.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.brand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),

                              const SizedBox(height: 8),

                              Center(
                                child: Container(
                                  width: 45,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: AppColors.gold,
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
          ],
        ),
      ),
    );
  }
}

class PortalAccessDeniedCard extends StatelessWidget {
  const PortalAccessDeniedCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: softBackgroundDecoration(),
        child: Stack(
          children: [
            const LogoWatermark(
              centered: true,
              opacity: 0.035,
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(26),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 390),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 34,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.paleSage.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: AppColors.sageBorder,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.darkGreen.withValues(
                              alpha: 0.07,
                            ),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/icon/facilitrack_horizontal_transparent.png',
                            width: 210,
                            height: 85,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 20),

                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.sage.withValues(alpha: 0.35),
                                  AppColors.gold.withValues(alpha: 0.22),
                                ],
                              ),
                            ),
                            child: const Icon(
                              Icons.lock_person_rounded,
                              size: 42,
                              color: AppColors.darkGreen,
                            ),
                          ),

                          const SizedBox(height: 24),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: const Text(
                              'ADMIN PORTAL ACCESS',
                              style: TextStyle(
                                color: AppColors.forest,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                            ),
                          ),

                          const SizedBox(height: 17),

                          const Text(
                            'Access Restricted',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.forest,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            'This account is not authorized to access the Admin Portal. Please sign in using an authorized school personnel account.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                              height: 1.7,
                            ),
                          ),

                          const SizedBox(height: 25),

                          SizedBox(
                            width: double.infinity,
                            height: 53,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.darkGreen,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_back_rounded,
                                    size: 19,
                                  ),
                                  SizedBox(width: 9),
                                  Text(
                                    'Return to Student Portal',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          const Text(
                            'FACILITRACK',
                            style: TextStyle(
                              color: AppColors.brand,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                            ),
                          ),

                          const SizedBox(height: 5),

                          const Text(
                            'Campus reporting made simple.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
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
    );
  }
}
