import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/response_service.dart';
import '../utils/app_colors.dart';
import '../utils/validators.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_widgets.dart';
import 'admin/admin_layout.dart';
import 'complete_account_screen.dart';
import 'login.dart';
import 'main_layout.dart';
import 'signup.dart';

/// Opens the right screen after a Google sign-in: Admin, "Complete your
/// account" (new Google account), or Home.
void openAfterGoogleSignIn(BuildContext context) {
  final Widget page;
  if (AuthService.isCurrentAdmin) {
    page = AdminLayout(name: AuthService.currentName);
  } else if (AuthService.needsAccountSetup) {
    page = const CompleteAccountScreen();
  } else {
    unawaited(ResponseService.loadMe());
    page = MainLayout(
      name: AuthService.currentName,
      email: AuthService.currentEmail ?? '',
    );
  }
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => page),
        (route) => false,
  );
}

/// After "Get Started" (and after Log Out): Create Account, Log In, or
/// Continue with Google.
class AuthChoicePage extends StatefulWidget {
  const AuthChoicePage({super.key});

  @override
  State<AuthChoicePage> createState() => _AuthChoicePageState();
}

class _AuthChoicePageState extends State<AuthChoicePage> {
  bool _googleBusy = false;

  // Google account picker opens inside the app (no browser).
  Future<void> _continueWithGoogle() async {
    if (_googleBusy) return;
    setState(() => _googleBusy = true);
    final bool signedIn;
    try {
      signedIn = await AuthService.signInWithGoogle();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _googleBusy = false);
      showAuthMessage(context, e.message);
      return;
    }
    if (!mounted) return;
    if (!signedIn) {
      setState(() => _googleBusy = false); // picker was closed
      return;
    }
    openAfterGoogleSignIn(context);
  }

  Widget _outlineButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: kBlue,
          side: const BorderSide(color: kBlue, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _orDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Row(
        children: [
          Expanded(child: Divider(color: kCardBorder)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('or', style: TextStyle(color: kHintGray, fontSize: 12)),
          ),
          Expanded(child: Divider(color: kCardBorder)),
        ],
      ),
    );
  }

  Widget _googleButton() {
    // Official Google "G" logo (assets/google_logo.png). If the file is
    // missing, a plain icon is shown instead.
    final Widget logo = Image.asset(
      'assets/google_logo.png',
      width: 20,
      height: 20,
      errorBuilder: (context, error, stack) =>
      const Icon(Icons.login, size: 20, color: Colors.black54),
    );

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: _googleBusy ? null : _continueWithGoogle,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black87,
          disabledBackgroundColor: Colors.white,
          side: BorderSide(color: Colors.grey.shade300),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: _googleBusy
            ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: kBlue),
        )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            logo,
            const SizedBox(width: 12),
            const Text(
              'Continue with Google',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      panelTopFraction: 0.42,
      curveOnRight: true,
      title: 'Welcome to Pawnder!',
      children: [
        const SizedBox(height: 12),
        AuthButton(
          text: 'Create Account',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SignUpPage()),
          ),
        ),
        const SizedBox(height: 12),
        _outlineButton(
          'Log In',
              () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
        ),
        _orDivider(),
        _googleButton(),
      ],
    );
  }
}