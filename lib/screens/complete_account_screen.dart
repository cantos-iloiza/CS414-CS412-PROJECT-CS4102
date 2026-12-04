import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/response_service.dart';
import '../utils/app_colors.dart';
import '../utils/name_format.dart';
import '../utils/validators.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/rescuer_form.dart';
import '../widgets/terms_dialog.dart';
import 'auth_choice.dart';
import 'main_layout.dart';

/// Shown once after the FIRST Google sign-in: choose Community Member or
/// Professional Rescuer (same form as Sign Up) and agree to the Terms.
/// If the app is closed before finishing, it shows again on the next open.
class CompleteAccountScreen extends StatefulWidget {
  const CompleteAccountScreen({super.key});

  @override
  State<CompleteAccountScreen> createState() => _CompleteAccountScreenState();
}

class _CompleteAccountScreenState extends State<CompleteAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  AccountType _accountType = AccountType.community;
  final RescuerFormControllers _rescuer = RescuerFormControllers();
  bool _agreedToTerms = false;
  bool _busy = false;

  @override
  void dispose() {
    _rescuer.dispose();
    super.dispose();
  }

  Future<void> _showTerms() async {
    final bool accepted =
    await showTermsDialog(context, alreadyAgreed: _agreedToTerms);
    if (!mounted) return;
    if (accepted) setState(() => _agreedToTerms = true);
  }

  Future<void> _continue() async {
    if (_busy) return;
    if (!_agreedToTerms) {
      showAuthMessage(
          context, 'Please read and agree to the Terms & Conditions.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final bool applying = _accountType == AccountType.professional;
    setState(() => _busy = true);
    try {
      await AuthService.completeAccountSetup(
        applying
            ? {
          'organization': _rescuer.organization.text.trim(),
          'role_in_org': _rescuer.roleInOrg.text.trim(),
          'contact_person': _rescuer.contactPerson.text.trim(),
          'contact_number': _rescuer.contactNumber.text.trim(),
          'official_page': _rescuer.officialPage.text.trim(),
        }
            : null,
      );
    } on AuthFailure catch (e) {
      if (mounted) showAuthMessage(context, e.message);
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;

    unawaited(ResponseService.loadMe());
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => MainLayout(
          name: AuthService.currentName,
          email: AuthService.currentEmail ?? '',
        ),
      ),
          (route) => false,
    );
    if (applying) {
      messenger.showSnackBar(const SnackBar(
        content:
        Text('Welcome! Your rescuer application is pending verification.'),
      ));
    }
  }

  Future<void> _logOut() async {
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthChoicePage()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String name = firstName(AuthService.currentName);
    final String email = AuthService.currentEmail ?? '';

    return PopScope(
      canPop: false, // finish this step or log out
      child: AuthLayout(
        panelTopFraction: 0.30,
        curveOnRight: false,
        title: 'Complete Your Account',
        children: [
          Text(
            name.isEmpty ? 'One more step!' : 'Hi, $name! One more step.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: kNavy,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Signed in with Google as $email',
              textAlign: TextAlign.center,
              style: TextStyle(color: kHintGray, fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          Form(
            key: _formKey,
            child: Column(
              children: [
                AccountTypeSelector(
                  value: _accountType,
                  onChanged: (v) => setState(() => _accountType = v),
                ),
                if (_accountType == AccountType.professional) ...[
                  const SizedBox(height: 14),
                  const RescuerPendingNote(),
                  const SizedBox(height: 14),
                  RescuerFormFields(controllers: _rescuer),
                ],
                const SizedBox(height: 14),

                // TERMS AND CONDITIONS CHECKBOX
                Row(
                  children: [
                    Checkbox(
                      value: _agreedToTerms,
                      activeColor: kBlue,
                      onChanged: (value) {
                        if (value == false) {
                          setState(() => _agreedToTerms = false);
                        } else {
                          _showTerms();
                        }
                      },
                    ),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'I agree to the ',
                            style: TextStyle(fontSize: 12),
                          ),
                          GestureDetector(
                            onTap: _showTerms,
                            child: const Text(
                              'Terms & Conditions',
                              style: TextStyle(
                                color: kBlue,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AuthButton(
                  text: _busy ? 'Saving...' : 'Continue',
                  onPressed: _continue,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AuthLink(
            text: 'Not you? Log out.',
            onTap: _logOut,
          ),
        ],
      ),
    );
  }
}