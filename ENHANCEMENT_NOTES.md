# FaciliTrack enhancement notes

No new Flutter dependencies were added (`pubspec.yaml` is unchanged). Logo, colors, assets, package id and Firebase config are untouched.

## What changed

**New files (lib/)**
| File | Purpose |
|---|---|
| `auth_gate.dart` | Chooses login vs. app from the saved Firebase session (session persistence) |
| `main_shell.dart` | Home / My Reports / Account bottom navigation (tabs stay alive) |
| `register_page.dart` | Registration form + gender dialog + success screen (replaces the old stub) |
| `forgot_password_page.dart` | Real `sendPasswordResetEmail` flow |
| `account_page.dart` | Profile from `users/{uid}` + confirmed logout |
| `notifications_page.dart` | Bell with unread badge + notifications list / mark read |
| `notification_service.dart`, `user_profile.dart` | Firestore access |
| `ui_kit.dart`, `validators.dart`, `auth_helpers.dart` | Shared styles (same colors as login/dashboard), validators, error messages |

**Edited files** - `main.dart` (home = `AuthGate`), `login_page.dart` (Forgot Password, Create an Account, shared error mapping; navigation now handled by AuthGate), `dashboard_page.dart` (real name, working bell, newest-report fix, "View all" switches tab, header logout moved to Account), `reports_page.dart` (restyled to match; same query/edit/delete), `report_defect_page.dart` (report + "submitted" notification in one batch, double-submit guard, empty-field check), `edit_report_page.dart` (status editable by staff only).

**Backend (new)** - `firestore.rules`, `functions/` (Cloud Function), `firebase.json` (added `firestore` + `functions` entries only).

## Behavior changes you should know about
1. **Status is now staff-only.** Before, any user could set their own report to "Resolved" in the Edit screen. Owners now see status read-only; the rules enforce it too.
2. **Header logout icon removed**; logout is on the Account tab (with confirmation), matching your dashboard concept.
3. Login no longer calls `Navigator.pushReplacement`; `AuthGate` swaps screens when the session changes.
4. Registration requires password >= 8 characters.
5. "Latest report" on Home used `docs.first` (arbitrary order); it is now the newest by `createdAt`.

## Firebase setup (manual)
1. Console > Authentication > Sign-in method: make sure **Email/Password** is enabled.
2. Publish rules: `firebase deploy --only firestore:rules` (or paste `firestore.rules` into Console > Firestore > Rules).
3. Status-change notifications need the Cloud Function (**Blaze plan required**):
   `cd functions && npm install && cd .. && firebase deploy --only functions`
4. Make a staff account: register normally, then in Console > Firestore > `users/{uid}` add field `role` = `staff` (or `admin`). Clients cannot write `role`.
5. Existing reports are unchanged. Existing Auth accounts have no `users/{uid}` profile; the Account tab shows "Not set" for those until a profile is added (profile editing is not implemented).

## What is NOT done
- **Push notifications (FCM)**: not implemented. Notifications are in-app only (Firestore listeners).
- **Admin/staff screen**: none exists. Staff can change status in the Console, or via the Edit screen only for reports they own. A staff dashboard listing all reports is the next thing to build; the rules and Cloud Function already support it.
- "Additional information requested" notifications fire when status is set to `Needs Info`, which the app's status list doesn't offer yet.
- Profile editing, email change, email verification, username login: not implemented.

## Test checklist
- Register valid -> success screen -> Go to Log In -> sign in. Check `users/{uid}` and `usernames/{name}` in Firestore.
- Register with: empty fields, bad email, mismatched passwords, existing email, existing username (any casing) -> clear errors, no half-created Auth user.
- Wrong password; right password; kill and reopen app (should stay signed in); Logout -> login screen, back button doesn't return.
- Forgot Password with a real mailbox: email arrives, link sets new password, sign in with it.
- Submit a report: Home counters update, "Report Submitted" notification + badge appear. Submitting twice quickly creates one report.
- Open notifications: tap one -> unread dot clears and badge drops; "Mark all read".
- As staff, set a report's status to In Progress / Resolved -> owner gets one notification each (needs deployed function).
- As a normal user, confirm status field is read-only; try editing another user's report in the Rules Playground -> denied.
- Run `flutter pub get`, `flutter analyze`, `flutter test`.
