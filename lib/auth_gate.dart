
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'admin_dashboard_page.dart';
import 'auth_helpers.dart';
import 'login_page.dart';
import 'main_shell.dart';
import 'ui_kit.dart';

/// Routes signed-in users according to their Firestore profile role
/// and the portal they attempted to access.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  /// Keeps newly registered users on the registration/login flow
  /// until their profile has been saved and they are signed out.
  static final ValueNotifier<bool> registering =
  ValueNotifier<bool>(false);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: registering,
      builder: (context, isRegistering, child) {
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnapshot) {
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const _Splash();
            }

            final user = authSnapshot.data;

            if (user == null || isRegistering) {
              return const LoginPage();
            }

            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              key: ValueKey(user.uid),
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, profileSnapshot) {
                if (profileSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const _Splash();
                }

                if (profileSnapshot.hasError) {
                  return _ProfileLoadError(
                    message: 'Could not load your account profile.',
                    onSignOut: () async {
                      await FirebaseAuth.instance.signOut();
                      AuthPortalSession.requestedPortal = null;
                    },
                  );
                }

                final profile = profileSnapshot.data;
                final role = (profile?.data()?['role'] ?? '')
                    .toString()
                    .trim()
                    .toLowerCase();

                final isAdmin = role == 'technical_admin' ||
                    role == 'facilities_admin';

                final requestedPortal =
                    AuthPortalSession.requestedPortal;

                // An admin account must not enter the Student Portal.
                if (isAdmin &&
                    requestedPortal == AuthPortalSession.student) {
                  return const _WrongPortalAccess(
                    message:
                    'This account belongs to the Admin Portal. '
                        'Please sign in through the Admin Portal.',
                  );
                }

                // A student account must not enter the Admin Portal.
                if (!isAdmin &&
                    requestedPortal == AuthPortalSession.admin) {
                  return const _WrongPortalAccess(
                    message:
                    'This account is not authorized for the Admin Portal. '
                        'Please use a student account.',
                  );
                }

                // Authorized admins go to their assigned dashboard.
                if (isAdmin) {
                  return AdminDashboardPage(
                    key: ValueKey('${user.uid}_$role'),
                    adminRole: role,
                  );
                }

                // Regular users retain the existing Home / My Reports /
                // Account navigation.
                return MainShell(key: ValueKey(user.uid));
              },
            );
          },
        );
      },
    );
  }
}


class _WrongPortalAccess extends StatefulWidget {
  final String message;

  const _WrongPortalAccess({
    required this.message,
  });

  @override
  State<_WrongPortalAccess> createState() =>
      _WrongPortalAccessState();
}

class _WrongPortalAccessState extends State<_WrongPortalAccess> {
  bool isSigningOut = false;

  Future<void> _returnToLogin() async {
    if (isSigningOut) return;

    setState(() {
      isSigningOut = true;
    });

    try {
      await FirebaseAuth.instance.signOut();
      AuthPortalSession.requestedPortal = null;
    } catch (e) {
      if (mounted) {
        setState(() {
          isSigningOut = false;
        });
      }
    }
  }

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
                    constraints: const BoxConstraints(
                      maxWidth: 390,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 34,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.paleSage.withValues(
                          alpha: 0.88,
                        ),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: AppColors.sageBorder.withValues(
                            alpha: 0.85,
                          ),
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
                          // FaciliTrack logo.
                          Image.asset(
                            'assets/icon/facilitrack_horizontal_transparent.png',
                            width: 210,
                            height: 85,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 20),
                          // Decorative lock icon.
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
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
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
                              color: AppColors.gold.withValues(
                                alpha: 0.18,
                              ),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: const Text(
                              'PORTAL ACCESS NOTICE',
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
                            'Wrong Portal',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.forest,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),

                          const SizedBox(height: 12),

                          Text(
                            widget.message,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                              height: 1.7,
                            ),
                          ),

                          const SizedBox(height: 25),

                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.background.withValues(
                                alpha: 0.75,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.sageBorder,
                              ),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: AppColors.brand,
                                  size: 20,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Please use the correct portal for your account type.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 25),

                          SizedBox(
                            width: double.infinity,
                            height: 53,
                            child: ElevatedButton(
                              onPressed: isSigningOut
                                  ? null
                                  : _returnToLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.darkGreen,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor:
                                AppColors.darkGreen.withValues(
                                  alpha: 0.6,
                                ),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: isSigningOut
                                  ? const SizedBox(
                                height: 21,
                                width: 21,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                                  : const Row(
                                mainAxisAlignment:
                                MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_back_rounded,
                                    size: 19,
                                  ),
                                  SizedBox(width: 9),
                                  Text(
                                    'Return to Login',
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

class _ProfileLoadError extends StatelessWidget {
  final String message;
  final Future<void> Function() onSignOut;

  const _ProfileLoadError({
    required this.message,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: AppColors.darkGreen,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => onSignOut(),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icon/facilitrack_horizontal_transparent.png',
              width: 240,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
              const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(
              color: AppColors.darkGreen,
            ),
          ],
        ),
      ),
    );
  }
}