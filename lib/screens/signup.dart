import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../utils/app_colors.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/rescuer_form.dart';
import '../widgets/terms_dialog.dart';

import 'login.dart';
import 'verify_email.dart';

// ===============================
// SIGN UP PAGE
// ===============================

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _agreedToTerms = false;

  AccountType _accountType = AccountType.community;
  final RescuerFormControllers _rescuer = RescuerFormControllers();

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    _rescuer.dispose();
    super.dispose();
  }

  // SHOW TERMS AND CONDITIONS POPUP
  Future<void> _showTermsDialog() async {
    final bool accepted =
    await showTermsDialog(context, alreadyAgreed: _agreedToTerms);
    if (!mounted) return;
    if (accepted) setState(() => _agreedToTerms = true);
  }

  // SIGN UP FUNCTION
  bool _busy = false;

  Future<void> _signUp() async {
    if (_busy) return;

    if (!_agreedToTerms) {
      showAuthMessage(
        context,
        'Please read and agree to the Terms & Conditions.',
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final email = emailController.text.trim();

    final bool applying = _accountType == AccountType.professional;

    bool needsCode = false; // true = the user must enter the emailed code
    setState(() => _busy = true);
    try {
      needsCode = await AuthService.signUp(
        name: nameController.text,
        email: email,
        password: passwordController.text,
        rescuerApplication: applying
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

    // Confirm email is ON: go to the Enter code screen.
    if (needsCode) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              VerifyEmailPage(email: email, applying: applying),
        ),
      );
      return;
    }

    showAuthMessage(
      context,
      applying
          ? 'Account created! Your rescuer application is pending '
          'verification. Please log in.'
          : 'Account created! Please log in.',
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      panelTopFraction: 0.37,
      curveOnRight: false,
      title: 'Create An Account',
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              AuthField(
                label: 'Name',
                controller: nameController,
                validator: validateName,
              ),

              const SizedBox(height: 14),

              AuthField(
                label: 'Email',
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                validator: validateEmail,
              ),

              const SizedBox(height: 14),

              AuthField(
                label: 'Password',
                controller: passwordController,
                obscure: true,
                validator: validateNewPassword,
                onChanged: (_) => setState(() {}),
              ),
              PasswordChecklist(password: passwordController.text),

              const SizedBox(height: 14),

              // ACCOUNT TYPE: Community Member / Professional Rescuer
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Checkbox(
                    value: _agreedToTerms,
                    activeColor: kBlue,
                    onChanged: (value) {
                      if (value == false) {
                        setState(() {
                          _agreedToTerms = false;
                        });
                      } else {
                        _showTermsDialog();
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
                          onTap: _showTermsDialog,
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
                text: _busy ? 'Creating account...' : 'Sign Up',
                onPressed: _signUp,
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        AuthLink(
          text: 'Already have an account? Log in here.',
          onTap: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const LoginPage()),
            );
          },
        ),
      ],
    );
  }
}