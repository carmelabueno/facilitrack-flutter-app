import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'ui_kit.dart';
import 'user_profile.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage>
    with WidgetsBindingObserver {
  Stream<UserProfile?>? _profile;

  User? get _user => FirebaseAuth.instance.currentUser;

  static const Color forest = Color(0xFF193D30);
  static const Color middleGreen = Color(0xFF285541);
  static const Color lightGreen = Color(0xFF3C7058);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final uid = _user?.uid;
    if (uid != null) {
      _profile = UserService.watch(uid);
      _syncVerifiedEmailToProfile();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncVerifiedEmailToProfile();
    }
  }

  Future<void> _syncVerifiedEmailToProfile() async {
    try {
      final initialUser = FirebaseAuth.instance.currentUser;
      if (initialUser == null) return;

      await initialUser.reload();

      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) return;

      await user.getIdToken(true);

      if (!user.emailVerified) return;

      final db = FirebaseFirestore.instance;
      final userRef = db.collection('users').doc(user.uid);
      final profileSnapshot = await userRef.get();

      if (!profileSnapshot.exists) return;

      final oldEmail =
      (profileSnapshot.data()?['email'] ?? '').toString();
      final newEmail = user.email!.trim();

      if (oldEmail.toLowerCase() == newEmail.toLowerCase()) {
        return;
      }

      final batch = db.batch();
      final historyRef = userRef.collection('profile_history').doc();

      batch.update(userRef, {
        'email': newEmail,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      batch.set(historyRef, {
        'field': 'Email Address',
        'oldValue': oldEmail,
        'newValue': newEmail,
        'changedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      debugPrint('Email profile synchronization failed: $e');
    }
  }

  Future<void> _confirmLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need to sign in again to use FaciliTrack.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Log out',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    Navigator.of(context).popUntil((route) => route.isFirst);
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _editProfile(UserProfile profile) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(profile: profile),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: AppColors.darkGreen,
        ),
      );
    }
  }

  Future<void> _changeEmail() async {
    final user = _user;
    if (user == null || user.email == null) return;

    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ChangeEmailDialog(
        currentEmail: user.email!,
      ),
    );

    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Verification email sent. Check your new email address '
                'and follow the verification link.',
          ),
          duration: Duration(seconds: 6),
          backgroundColor: AppColors.darkGreen,
        ),
      );
    }
  }

  void _openHistory() {
    final uid = _user?.uid;
    if (uid == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileHistoryPage(uid: uid),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'My Account',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          const LogoWatermark(
            centered: true,
            opacity: 0.035,
          ),
          SafeArea(
            child: user == null
                ? const Center(
              child: Text(
                'Please log in to view your account.',
              ),
            )
                : StreamBuilder<UserProfile?>(
              stream: _profile,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'We could not load your profile. '
                          'Please check your connection.',
                    ),
                  );
                }

                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.darkGreen,
                    ),
                  );
                }

                final profile = snapshot.data;

                if (profile == null) {
                  return const Center(
                    child: Text(
                      'Your profile details are incomplete.',
                    ),
                  );
                }

                return _buildBody(profile);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.darkGreen,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  BoxDecoration _informationCardDecoration() {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.94),
          AppColors.paleSage.withValues(alpha: 0.55),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: AppColors.sageBorder.withValues(alpha: 0.85),
      ),
      boxShadow: [
        BoxShadow(
          color: forest.withValues(alpha: 0.055),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  Widget _buildEmailStatusChip(bool verified) {
    final color =
    verified ? AppColors.darkGreen : const Color(0xFF8A6414);

    final background = verified
        ? AppColors.mintSoft
        : AppColors.gold.withValues(alpha: 0.18);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            verified
                ? Icons.verified_rounded
                : Icons.info_outline_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            verified ? 'Verified' : 'Not verified',
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(UserProfile profile) {
    final email = profile.email.isNotEmpty
        ? profile.email
        : (_user?.email ?? '');

    final name = profile.fullName.isNotEmpty
        ? profile.fullName
        : 'FaciliTrack User';

    final username = profile.username;

    final birthday = profile.birthday != null
        ? formatDate(profile.birthday!)
        : '';

    final initial =
    name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // PROFILE BANNER
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  forest,
                  middleGreen,
                  lightGreen,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: forest.withValues(alpha: 0.18),
                  blurRadius: 22,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: const Text(
                    'MY ACCOUNT',
                    style: TextStyle(
                      color: AppColors.paleSage,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.55),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '@$username',
                            style: const TextStyle(
                              color: AppColors.paleSage,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.16),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Manage your personal information',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 26),

          // ACCOUNT ACTIONS
          _sectionTitle('Account Actions'),
          const SizedBox(height: 13),

          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _editProfile(profile),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 17,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.92),
                            AppColors.mintSoft.withValues(alpha: 0.65),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.sageBorder,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: forest.withValues(alpha: 0.045),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.edit_note_rounded,
                            color: AppColors.darkGreen,
                            size: 27,
                          ),
                          SizedBox(height: 13),
                          Text(
                            'Edit Profile',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Update your details',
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
              const SizedBox(width: 12),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _openHistory,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 17,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.92),
                            AppColors.paleSage.withValues(alpha: 0.75),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.sageBorder,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: forest.withValues(alpha: 0.045),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.history_rounded,
                            color: AppColors.darkGreen,
                            size: 27,
                          ),
                          SizedBox(height: 13),
                          Text(
                            'Change History',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'View previous updates',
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
            ],
          ),

          const SizedBox(height: 27),

          // PROFILE INFORMATION
          _sectionTitle('Profile Information'),
          const SizedBox(height: 5),
          const Padding(
            padding: EdgeInsets.only(left: 13),
            child: Text(
              'Your personal details registered in FaciliTrack.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 15),

          Container(
            padding: const EdgeInsets.fromLTRB(16, 17, 16, 17),
            decoration: _informationCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.darkGreen.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.badge_outlined,
                        color: AppColors.darkGreen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Personal Details',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Your registered account information',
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
                const SizedBox(height: 15),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.sageBorder.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Full Name',
                        value: profile.fullName,
                      ),
                      const _RowDivider(),
                      _InfoRow(
                        icon: Icons.alternate_email_rounded,
                        label: 'Username',
                        value: username,
                      ),
                      const _RowDivider(),
                      _InfoRow(
                        icon: Icons.cake_outlined,
                        label: 'Birthday',
                        value: birthday,
                      ),
                      const _RowDivider(),
                      _InfoRow(
                        icon: Icons.wc_rounded,
                        label: 'Gender',
                        value: profile.gender,
                      ),
                      const _RowDivider(),
                      _InfoRow(
                        icon: Icons.email_outlined,
                        label: 'Email Address',
                        value: email,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 27),

          // EMAIL SETTINGS
          _sectionTitle('Email Settings'),
          const SizedBox(height: 13),

          Container(
            padding: const EdgeInsets.fromLTRB(16, 17, 16, 17),
            decoration: _informationCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.darkGreen.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.email_outlined,
                        color: AppColors.darkGreen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Email Address',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Manage your account email',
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
                const SizedBox(height: 15),

                // CURRENT EMAIL + VERIFICATION STATUS
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: AppColors.sageBorder.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'CURRENT EMAIL ADDRESS',
                              style: TextStyle(
                                color: AppColors.placeholder,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildEmailStatusChip(
                            _user?.emailVerified ?? false,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.mail_outline_rounded,
                            size: 18,
                            color: AppColors.darkGreen,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              email.isEmpty
                                  ? 'No email address available'
                                  : email,
                              style: const TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 13),
                const Text(
                  'Need to use a different email address? '
                      'You can update it after verifying your new email.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 15),

                // CHANGE EMAIL BUTTON
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _changeEmail,
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: AppColors.gold,
                    ),
                    label: const Text(
                      'Change Email Address',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkGreen,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shadowColor: forest.withValues(alpha: 0.18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // LOG OUT
          SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text(
                'Log Out',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkGreen,
                foregroundColor: Colors.white,
                elevation: 2,
                shadowColor: forest.withValues(alpha: 0.18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 26),

          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'FaciliTrack • Colegio De La Ciudad De Tayabas',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.placeholder,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SHARED DIALOG COMPONENTS
// Used by both the Edit Profile and Change Email dialogs so they share the
// same size, header, input fields, notes, messages, and buttons.
// ---------------------------------------------------------------------------

const Color _dlgForest = Color(0xFF193D30);
const Color _dlgMiddle = Color(0xFF285541);
const Color _dlgLight = Color(0xFF3C7058);

const TextStyle _dlgInputTextStyle = TextStyle(
  color: AppColors.darkGreen,
  fontSize: 14,
  fontWeight: FontWeight.w600,
);

OutlineInputBorder _dialogBorder(Color color, {double width = 1}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: width),
  );
}

InputDecoration _dialogFieldDecoration({
  required String label,
  required String hint,
  required IconData icon,
  String? prefixText,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefixText,
    prefixStyle: const TextStyle(
      color: AppColors.darkGreen,
      fontWeight: FontWeight.w600,
    ),
    prefixIcon: Icon(icon, color: _dlgForest, size: 20),
    prefixIconConstraints: const BoxConstraints(
      minWidth: 44,
      minHeight: 44,
    ),
    suffixIcon: suffixIcon,
    suffixIconConstraints: const BoxConstraints(
      minWidth: 44,
      minHeight: 44,
    ),
    isDense: true,
    labelStyle: const TextStyle(
      color: AppColors.textSecondary,
      fontSize: 13,
    ),
    floatingLabelStyle: const TextStyle(
      color: _dlgForest,
      fontWeight: FontWeight.w600,
    ),
    hintStyle: const TextStyle(
      color: AppColors.placeholder,
      fontSize: 13,
    ),
    errorStyle: const TextStyle(
      color: AppColors.danger,
      fontSize: 11,
      height: 1.2,
    ),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.82),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 14,
    ),
    border: _dialogBorder(AppColors.sageBorder),
    enabledBorder: _dialogBorder(AppColors.sageBorder),
    disabledBorder: _dialogBorder(
      AppColors.sageBorder.withValues(alpha: 0.6),
    ),
    focusedBorder: _dialogBorder(_dlgForest, width: 1.5),
    errorBorder: _dialogBorder(AppColors.danger),
    focusedErrorBorder: _dialogBorder(AppColors.danger, width: 1.5),
  );
}

// Dialog frame: compact fixed header, scrollable body, fixed footer.
class _DialogShell extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool busy;
  final VoidCallback onClose;
  final Widget body;
  final Widget footer;

  const _DialogShell({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.busy,
    required this.onClose,
    required this.body,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: !busy,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 20,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppColors.sageBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: _dlgForest.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // HEADER (fixed)
                Container(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    keyboardOpen ? 10 : 14,
                    6,
                    keyboardOpen ? 10 : 14,
                  ),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _dlgForest,
                        _dlgMiddle,
                        _dlgLight,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: AppColors.gold,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (!keyboardOpen) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  color: Colors.white.withValues(
                                    alpha: 0.78,
                                  ),
                                  fontSize: 11.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: busy ? null : onClose,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 40,
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),

                // BODY (scrolls when needed)
                Flexible(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    child: body,
                  ),
                ),

                // FOOTER (fixed, always visible)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.55),
                    border: Border(
                      top: BorderSide(
                        color: AppColors.sageBorder.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  child: footer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Small information note shown under the form fields.
class _DialogNote extends StatelessWidget {
  final String text;

  const _DialogNote({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mintSoft.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.sageBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              color: _dlgForest,
              size: 16,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Animated error message shown inside the dialog body.
class _DialogMessage extends StatelessWidget {
  final String? message;

  const _DialogMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    final text = message;

    return SizedBox(
      width: double.infinity,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: text == null
            ? const SizedBox(width: double.infinity)
            : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.danger,
                  size: 17,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Cancel + primary action buttons with a loading state.
class _DialogActions extends StatelessWidget {
  final bool busy;
  final String primaryLabel;
  final String busyLabel;
  final IconData primaryIcon;
  final VoidCallback onPrimary;
  final VoidCallback onCancel;

  const _DialogActions({
    required this.busy,
    required this.primaryLabel,
    required this.busyLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 46,
            child: OutlinedButton(
              onPressed: busy ? null : onCancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: _dlgForest,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                side: const BorderSide(
                  color: AppColors.sageBorder,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: busy ? null : onPrimary,
              icon: busy
                  ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : Icon(primaryIcon, size: 18),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  busy ? busyLabel : primaryLabel,
                  maxLines: 1,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _dlgForest,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                _dlgForest.withValues(alpha: 0.65),
                disabledForegroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// CHANGE EMAIL DIALOG
// ---------------------------------------------------------------------------
class _ChangeEmailDialog extends StatefulWidget {
  final String currentEmail;

  const _ChangeEmailDialog({
    required this.currentEmail,
  });

  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _saving = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Hides the error message as soon as the user edits a field again.
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Your current password is incorrect.';
      case 'email-already-in-use':
        return 'That email address is already linked to an account.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Please check your password and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again later.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      case 'requires-recent-login':
        return 'Please sign in again, then retry this request.';
      case 'operation-not-allowed':
        return 'This email operation is not enabled in Firebase.';
      default:
        return e.message ?? 'Could not send the verification email.';
    }
  }

  Future<void> _sendVerification() async {
    if (!_formKey.currentState!.validate()) return;

    final newEmail = _emailController.text.trim();
    final password = _passwordController.text;

    if (newEmail.toLowerCase() ==
        widget.currentEmail.trim().toLowerCase()) {
      setState(() {
        _error =
        'Please enter an email address different from your current one.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null || user.email == null) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'Please sign in again to change your email.',
        );
      }

      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);
      await user.verifyBeforeUpdateEmail(newEmail);

      if (!mounted) return;
      Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = _authErrorMessage(e);
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Something went wrong. Please try again.';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _DialogShell(
      icon: Icons.mark_email_unread_outlined,
      title: 'Change Email Address',
      subtitle: 'Verify your new email to update it.',
      busy: _saving,
      onClose: () => Navigator.pop(context, false),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CURRENT EMAIL
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: AppColors.mintSoft.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.sageBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CURRENT EMAIL ADDRESS',
                    style: TextStyle(
                      color: AppColors.placeholder,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    widget.currentEmail,
                    style: const TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // NEW EMAIL
            TextFormField(
              controller: _emailController,
              enabled: !_saving,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              onChanged: (_) => _clearError(),
              style: _dlgInputTextStyle,
              decoration: _dialogFieldDecoration(
                label: 'New Email Address',
                hint: 'Enter your new email',
                icon: Icons.email_outlined,
              ),
              validator: (value) {
                final email = value?.trim() ?? '';

                if (email.isEmpty) {
                  return 'Please enter your new email address.';
                }

                if (!RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(email)) {
                  return 'Please enter a valid email address.';
                }

                return null;
              },
            ),

            const SizedBox(height: 12),

            // CURRENT PASSWORD
            TextFormField(
              controller: _passwordController,
              enabled: !_saving,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              onChanged: (_) => _clearError(),
              onFieldSubmitted: (_) {
                if (!_saving) _sendVerification();
              },
              style: _dlgInputTextStyle,
              decoration: _dialogFieldDecoration(
                label: 'Current Password',
                hint: 'Confirm it is you',
                icon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  onPressed: _saving
                      ? null
                      : () => setState(
                        () => _hidePassword = !_hidePassword,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your current password.';
                }
                return null;
              },
            ),

            const SizedBox(height: 12),

            const _DialogNote(
              text: 'We will send a verification link to your new email '
                  'address. Your account email changes only after you '
                  'verify it.',
            ),

            _DialogMessage(message: _error),
          ],
        ),
      ),
      footer: _DialogActions(
        busy: _saving,
        primaryLabel: 'Send Verification Email',
        busyLabel: 'Sending...',
        primaryIcon: Icons.send_rounded,
        onPrimary: _sendVerification,
        onCancel: () => Navigator.pop(context, false),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// EDIT PROFILE DIALOG
// ---------------------------------------------------------------------------
class _EditProfileDialog extends StatefulWidget {
  final UserProfile profile;

  const _EditProfileDialog({required this.profile});

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.profile.fullName,
    );
    _usernameController = TextEditingController(
      text: widget.profile.username,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  // Hides the error message as soon as the user edits a field again.
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Please enter your full name.');
      return;
    }

    if (!RegExp(r'^[a-zA-Z0-9._]{3,20}$').hasMatch(username)) {
      setState(() {
        _error = 'Username must be 3–20 characters and use only '
            'letters, numbers, dots, or underscores.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await UserService.updateProfile(
        uid: widget.profile.uid,
        fullName: name,
        username: username,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } on UsernameTakenException {
      if (!mounted) return;

      setState(() {
        _error = 'That username is already taken.';
        _saving = false;
      });
    } on UsernameCooldownException catch (e) {
      if (!mounted) return;

      final date =
          '${e.nextAllowedAt.month.toString().padLeft(2, '0')}/'
          '${e.nextAllowedAt.day.toString().padLeft(2, '0')}/'
          '${e.nextAllowedAt.year}';

      setState(() {
        _error = 'You can change your username again on $date. '
            'Your profile changes were not saved. Please try again '
            'after the cooldown period.';
        _saving = false;
      });
    } on InvalidUsernameException {
      if (!mounted) return;

      setState(() {
        _error = 'Username must be 3–20 characters and use only '
            'letters, numbers, dots, or underscores.';
        _saving = false;
      });
    } on ProfileNotFoundException {
      if (!mounted) return;

      setState(() {
        _error = 'We could not find your profile. '
            'Please sign in again and try once more.';
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Could not save your profile. Please try again.';
        _saving = false;
      });
    }
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? prefixText,
    bool isUsername = false,
    TextCapitalization capitalization = TextCapitalization.none,
    TextInputAction action = TextInputAction.next,
    VoidCallback? onSubmit,
  }) {
    return TextField(
      controller: controller,
      enabled: !_saving,
      autocorrect: false,
      enableSuggestions: !isUsername,
      keyboardType: isUsername ? TextInputType.text : TextInputType.name,
      textCapitalization: capitalization,
      textInputAction: action,
      onChanged: (_) => _clearError(),
      onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
      style: _dlgInputTextStyle,
      decoration: _dialogFieldDecoration(
        label: label,
        hint: hint,
        icon: icon,
        prefixText: prefixText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _DialogShell(
      icon: Icons.edit_note_rounded,
      title: 'Edit Profile',
      subtitle: 'Update your name and username.',
      busy: _saving,
      onClose: () => Navigator.pop(context, false),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildField(
            controller: _nameController,
            label: 'Full Name',
            hint: 'Enter your full name',
            icon: Icons.person_outline_rounded,
            capitalization: TextCapitalization.words,
          ),

          const SizedBox(height: 12),

          _buildField(
            controller: _usernameController,
            label: 'Username',
            hint: 'Choose a username',
            icon: Icons.alternate_email_rounded,
            prefixText: '@',
            isUsername: true,
            action: TextInputAction.done,
            onSubmit: () {
              if (!_saving) _save();
            },
          ),

          const SizedBox(height: 12),

          const _DialogNote(
            text: 'Username: 3–20 characters using letters, numbers, '
                'dots, or underscores. It must be unique and can be '
                'changed once every 14 days.',
          ),

          _DialogMessage(message: _error),
        ],
      ),
      footer: _DialogActions(
        busy: _saving,
        primaryLabel: 'Save Changes',
        busyLabel: 'Saving...',
        primaryIcon: Icons.check_rounded,
        onPrimary: _save,
        onCancel: () => Navigator.pop(context, false),
      ),
    );
  }
}

// PROFILE HISTORY PAGE
class ProfileHistoryPage extends StatefulWidget {
  final String uid;

  const ProfileHistoryPage({super.key, required this.uid});

  @override
  State<ProfileHistoryPage> createState() => _ProfileHistoryPageState();
}

class _ProfileHistoryPageState extends State<ProfileHistoryPage> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _historyStream;

  static const Color forest = Color(0xFF193D30);
  static const Color middleGreen = Color(0xFF285541);
  static const Color lightGreen = Color(0xFF3C7058);

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();

    _historyStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .collection('profile_history')
        .orderBy('changedAt', descending: true)
        .snapshots();
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  DateTime? _toDate(dynamic value) {
    if (value is! Timestamp) return null;
    return value.toDate().toLocal();
  }

  String _dateLabel(dynamic value) {
    final date = _toDate(value);
    if (date == null) return 'Date unavailable';

    return '${_months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _timeLabel(dynamic value) {
    final date = _toDate(value);
    if (date == null) return '';

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  String _stampLabel(dynamic value) {
    final date = _dateLabel(value);
    final time = _timeLabel(value);

    return time.isEmpty ? date : '$date • $time';
  }

  IconData _iconForField(String field) {
    switch (field) {
      case 'Username':
        return Icons.alternate_email_rounded;
      case 'Email Address':
        return Icons.email_outlined;
      default:
        return Icons.person_outline_rounded;
    }
  }

  Color _colorForField(String field) {
    switch (field) {
      case 'Username':
        return const Color(0xFF547A9B);
      case 'Email Address':
        return const Color(0xFFB28A3E);
      default:
        return forest;
    }
  }

  String _previousLabel(String field) {
    switch (field) {
      case 'Username':
        return 'Previous Username';
      case 'Email Address':
        return 'Previous Email Address';
      default:
        return 'Previous Name';
    }
  }

  String _newLabel(String field) {
    switch (field) {
      case 'Username':
        return 'New Username';
      case 'Email Address':
        return 'New Email Address';
      default:
        return 'New Name';
    }
  }

  // ---------------------------------------------------------------------------
  // WIDGETS
  // ---------------------------------------------------------------------------

  Widget _buildStatTile({
    required String label,
    required String value,
    required Color valueColor,
    required double valueSize,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.paleSage.withValues(alpha: 0.9),
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: valueColor,
                fontSize: valueSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryHeader(int count, dynamic lastChangedAt) {
    final lastUpdate = _toDate(lastChangedAt) == null
        ? '—'
        : _dateLabel(lastChangedAt);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            forest,
            middleGreen,
            lightGreen,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: forest.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.history_rounded,
                  color: AppColors.gold,
                  size: 25,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Profile Change History',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'A record of the changes made to your '
                          'account information.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildStatTile(
                  label: 'TOTAL UPDATES',
                  value: '$count',
                  valueColor: AppColors.gold,
                  valueSize: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatTile(
                  label: 'LAST UPDATE',
                  value: lastUpdate,
                  valueColor: Colors.white,
                  valueSize: 15,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 4,
              height: 21,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                ),
              ),
            ),
            SizedBox(width: 9),
            Expanded(
              child: Text(
                'Previous Updates',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(
              'Newest first',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
        SizedBox(height: 5),
        Padding(
          padding: EdgeInsets.only(left: 13),
          child: Text(
            'Changes to your name, username, and email address.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildValuePanel({
    required String label,
    required String value,
    required bool isNew,
  }) {
    final accent = isNew ? forest : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isNew
            ? AppColors.mintSoft.withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isNew
              ? AppColors.sageBorder
              : AppColors.sageBorder.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isNew
                      ? AppColors.darkGreen
                      : AppColors.placeholder,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.65,
                  ),
                ),
              ),
              if (isNew)
                const Icon(
                  Icons.check_circle_rounded,
                  color: forest,
                  size: 15,
                ),
            ],
          ),
          const SizedBox(height: 7),
          SelectableText(
            value.isEmpty ? 'Not available' : value,
            style: TextStyle(
              color: isNew ? forest : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: isNew ? FontWeight.w700 : FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransition(Color accent) {
    final line = Expanded(
      child: Container(
        height: 1,
        color: AppColors.sageBorder.withValues(alpha: 0.7),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          line,
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.arrow_downward_rounded,
                  size: 13,
                  color: accent,
                ),
                const SizedBox(width: 4),
                Text(
                  'CHANGED TO',
                  style: TextStyle(
                    color: accent,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          line,
        ],
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> data) {
    final field = (data['field'] ?? 'Profile').toString();
    final oldValue = (data['oldValue'] ?? '').toString();
    final newValue = (data['newValue'] ?? '').toString();

    final accent = _colorForField(field);

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.96),
            AppColors.paleSage.withValues(alpha: 0.58),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.sageBorder.withValues(alpha: 0.85),
        ),
        boxShadow: [
          BoxShadow(
            color: forest.withValues(alpha: 0.055),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // CARD HEADER
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _iconForField(field),
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$field Updated',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 13,
                          color: AppColors.placeholder,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _stampLabel(data['changedAt']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // PREVIOUS VALUE → NEW VALUE
          _buildValuePanel(
            label: _previousLabel(field),
            value: oldValue,
            isNew: false,
          ),
          _buildTransition(accent),
          _buildValuePanel(
            label: _newLabel(field),
            value: newValue,
            isNew: true,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: 28,
          vertical: 20,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 32,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
              color: AppColors.sageBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: forest.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 75,
                height: 75,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.mintSoft,
                      AppColors.paleSage,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(23),
                ),
                child: const Icon(
                  Icons.history_rounded,
                  size: 37,
                  color: forest,
                ),
              ),
              const SizedBox(height: 19),
              const Text(
                'No Profile Changes Yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your successful name, username, and email '
                    'changes will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: AppColors.danger,
            ),
            SizedBox(height: 12),
            Text(
              'Could not load profile history.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.darkGreen),
        title: const Text(
          'Change History',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          const LogoWatermark(
            centered: true,
            opacity: 0.035,
          ),
          SafeArea(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _historyStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildErrorState();
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.darkGreen,
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) {
                  return _buildEmptyState();
                }

                final lastChangedAt = docs.first.data()['changedAt'];

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                  itemCount: docs.length + 2,
                  itemBuilder: (context, index) {
                    // Banner and section title
                    if (index == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHistoryHeader(docs.length, lastChangedAt),
                          const SizedBox(height: 25),
                          _buildSectionHeader(),
                          const SizedBox(height: 14),
                        ],
                      );
                    }

                    // Footer
                    if (index == docs.length + 1) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Center(
                          child: Text(
                            'FaciliTrack • Account Activity',
                            style: TextStyle(
                              color: AppColors.placeholder,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      );
                    }

                    // History cards
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 13),
                      child: _buildHistoryCard(docs[index - 1].data()),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// PROFILE INFORMATION ROWS
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: Divider(
        height: 1,
        color: AppColors.sageBorder,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.mintSoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: AppColors.darkGreen,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.placeholder,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value.isEmpty ? 'Not set' : value,
                  style: TextStyle(
                    color: value.isEmpty
                        ? AppColors.placeholder
                        : AppColors.darkGreen,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}