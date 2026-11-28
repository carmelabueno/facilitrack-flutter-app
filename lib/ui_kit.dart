import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// FaciliTrack color palette: warm cream, sage and forest green, with
/// muted golden-yellow accents taken from the logo.
class AppColors {
  // Backgrounds
  static const cream = Color(0xFFF8F6EE);
  static const ivory = Color(0xFFFCFBF6);

  // Greens
  static const forest = Color(0xFF1B5E20);
  static const brand = Color(0xFF2E6B3A);
  static const sage = Color(0xFFA8BCA2);
  static const paleSage = Color(0xFFE7EDE1);


  // Golden-yellow accents
  static const gold = Color(0xFFE7B83F); // soft golden yellow
  static const paleGold = Color(0xFFF5E8BE); // pale warm gold
  static const amber = Color(0xFFD97706);

  // Surfaces and borders
  static const offWhite = Color(0xFFF6F7F1);
  static const sageBorder = Color(0xFFDCE4D6);

  // Text
  static const textPrimary = Color(0xFF203B2D);
  static const textSecondary = Color(0xFF707B72);
  static const placeholder = Color(0xFF8A948B);

  // Errors / destructive actions (kept soft to suit the palette)
  static const danger = Color(0xFFB3382F);
  static const dangerSoft = Color(0xFFF6E3E0);

  // ---- Names already used throughout the app (now mapped to the palette) --
  static const darkGreen = forest;
  static const background = cream;
  static const amberSoft = paleGold;
  static const mintSoft = paleSage;
  static const fieldBorder = sageBorder;
  static const cardBorder = sageBorder;
  static const fieldBackground = offWhite;
  static const mutedGreen = brand;
  static const goldSoft = paleGold;
}

/// Shared corner radii.
class AppRadius {
  static const double field = 16;
  static const double button = 18;
  static const double card = 22;
  static const double small = 14;
}

/// Soft, diffused shadows.
class AppShadows {
  static List<BoxShadow> get soft => [
        BoxShadow(
          color: AppColors.forest.withValues(alpha: 0.06),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

  static List<BoxShadow> get card => [
        BoxShadow(
          color: AppColors.forest.withValues(alpha: 0.08),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.02),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];
}

/// Consistent input styling for login, registration, and other forms.
InputDecoration appInputDecoration({
  required String hint,
  required IconData icon,
  Widget? suffix,
}) {
  OutlineInputBorder border(Color color, [double width = 1.2]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.field),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      color: AppColors.placeholder,
      fontSize: 14.5,
    ),
    prefixIcon: Icon(icon, color: AppColors.brand, size: 21),
    suffixIcon: suffix,
    filled: true,
    fillColor: AppColors.offWhite,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    border: border(AppColors.sageBorder),
    enabledBorder: border(AppColors.sageBorder),
    focusedBorder: border(AppColors.brand, 1.8),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 1.8),
  );
}

/// Bold green label above each form field.
class FieldLabel extends StatelessWidget {
  final String text;

  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppColors.forest,
        ),
      ),
    );
  }
}

/// White form card with a light sage border and a soft shadow.
BoxDecoration formCardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(AppRadius.card + 4),
    border: Border.all(color: AppColors.sageBorder, width: 1.2),
    boxShadow: AppShadows.card,
  );
}

/// White rounded card used for dashboard lists and stat cards.
BoxDecoration listCardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(AppRadius.card),
    border: Border.all(color: AppColors.sageBorder, width: 1.2),
    boxShadow: AppShadows.soft,
  );
}

/// Full-width forest-green primary button.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? trailingIcon;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.trailingIcon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.forest,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.forest.withValues(alpha: 0.6),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: 8),
                    Icon(trailingIcon, size: 20),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Full-width outlined secondary button (ivory fill, thin green outline).
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.forest,
          backgroundColor: AppColors.ivory,
          side: const BorderSide(color: AppColors.brand, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}


/// Faint logo watermark used across FaciliTrack.
class LogoWatermark extends StatelessWidget {
  final double right;
  final double top;
  final double opacity;
  final bool centered;

  const LogoWatermark({
    super.key,
    this.right = -65,
    this.top = 150,
    this.opacity = 0.045,
    this.centered = false,
  });

  @override
  Widget build(BuildContext context) {
    final watermark = IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Image.asset(
          'assets/icon/facilitrack_main.png',
          width: 260,
          height: 260,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
          const SizedBox.shrink(),
        ),
      ),
    );

    if (centered) {
      return Center(child: watermark);
    }

    return Positioned(
      right: right,
      top: top,
      child: watermark,
    );
  }
}

/// Subtle cream-to-sage vertical gradient for full-screen backgrounds.
BoxDecoration softBackgroundDecoration() {
  return const BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.cream, AppColors.cream, AppColors.paleSage],
      stops: [0.0, 0.6, 1.0],
    ),
  );
}

/// Wraps a screen body with the subtle cream-to-sage background.
class SoftBackground extends StatelessWidget {
  final Widget child;
  const SoftBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: softBackgroundDecoration(),
      child: SizedBox.expand(child: child),
    );
  }
}

/// Small pill showing a report status. Status values are unchanged; only
/// the colors are restyled.
class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    Color background;
    Color foreground;
    Color border;

    switch (status.toLowerCase()) {
      case 'resolved':
        background = AppColors.forest;
        foreground = Colors.white;
        border = AppColors.forest;
        break;
      case 'in progress':
        background = AppColors.paleSage;
        foreground = AppColors.forest;
        border = AppColors.sage;
        break;
      default: // Pending and any other value
        background = AppColors.paleGold;
        foreground = AppColors.amber;
        border = AppColors.gold.withValues(alpha: 0.55);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Formats a date, e.g. "Oct 10, 2026".
String formatDate(DateTime date) {
  return '${_months[date.month - 1]} ${date.day}, ${date.year}';
}

/// Formats relative time, e.g. "5 min ago".
String timeAgo(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);

  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';

  return formatDate(time);
}

/// Safely reads a Firestore Timestamp.
DateTime? readTimestamp(Object? value) {
  if (value is Timestamp) return value.toDate();
  return null;
}

/// Sorts newest reports first. Unresolved server timestamps sort first.
int compareNewestFirst(
    Map<String, dynamic> a,
    Map<String, dynamic> b, {
      String field = 'createdAt',
    }) {
  final aTime = readTimestamp(a[field]);
  final bTime = readTimestamp(b[field]);

  if (aTime == null && bTime == null) return 0;
  if (aTime == null) return -1;
  if (bTime == null) return 1;

  return bTime.compareTo(aTime);
}
