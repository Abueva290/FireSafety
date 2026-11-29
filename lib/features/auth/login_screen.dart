import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_input.dart';
import 'auth_layout.dart';
import 'auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _hidePassword = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus(); // close the keyboard
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthService>();
    setState(() {
      _loading = true;
      _error = null;
    });

    final error = await auth.signIn(_email.text, _password.text);

    // On success the router moves us to the home screen by itself.
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  /// Firebase emails a link to choose a new password.
  Future<void> _forgotPassword() async {
    final auth = context.read<AuthService>();
    final messenger = ScaffoldMessenger.of(context);
    final email = _email.text.trim();

    if (Validators.email(email) != null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Type your email above first, then tap Forgot password.'),
        ),
      );
      return;
    }
    final error = await auth.resetPassword(email);
    messenger.showSnackBar(
      SnackBar(content: Text(error ?? 'Password reset link sent to $email.')),
    );
  }

  /// Fills the form with a test account (for demo and testing).
  void _useTestAccount(String email) {
    setState(() {
      _email.text = email;
      _password.text = 'password123';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Sign in',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('Email'),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: appInputDecoration(
                hint: 'you@example.com',
                icon: Icons.mail_outline,
              ),
              validator: Validators.email,
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const FieldLabel('Password'),
                TextButton(
                  onPressed: _forgotPassword,
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(
                      color: AppColors.redDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _submit(),
              decoration: appInputDecoration(
                hint: 'Your password',
                icon: Icons.lock_outline,
                suffix: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              validator: (v) => Validators.notEmpty(v, 'Password'),
            ),

            if (_error != null) ...[
              const SizedBox(height: 16),
              FormErrorBox(_error!),
            ],
            const SizedBox(height: 24),

            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Sign in'),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'New to FireSafe?',
                  style: TextStyle(color: AppColors.muted),
                ),
                TextButton(
                  onPressed: () => context.push('/register'),
                  child: const Text(
                    'Create an account',
                    style: TextStyle(
                      color: AppColors.redDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ---------- Test accounts (remove before final submission) ----------
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.ground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Test accounts (password: password123)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('Customer'),
                        onPressed: () =>
                            _useTestAccount('customer@firesafe.test'),
                      ),
                      ActionChip(
                        label: const Text('Owner'),
                        onPressed: () => _useTestAccount('owner@firesafe.test'),
                      ),
                      ActionChip(
                        label: const Text('Staff'),
                        onPressed: () => _useTestAccount('staff@firesafe.test'),
                      ),
                    ],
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
