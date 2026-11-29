import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_input.dart';
import 'auth_layout.dart';
import 'auth_service.dart';

/// Customer sign-up. (Owner and staff accounts are created by the owner.)
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _hidePassword = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthService>();
    setState(() {
      _loading = true;
      _error = null;
    });

    final error = await auth.register(
      name: _name.text,
      email: _email.text,
      phone: _phone.text,
      password: _password.text,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final eyeButton = IconButton(
      tooltip: _hidePassword ? 'Show password' : 'Hide password',
      icon: Icon(
        _hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: () => setState(() => _hidePassword = !_hidePassword),
    );

    return AuthLayout(
      title: 'Create an account',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('Full name'),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: appInputDecoration(
                hint: 'Juan Dela Cruz',
                icon: Icons.person_outline,
              ),
              validator: (v) => Validators.notEmpty(v, 'Full name'),
            ),
            const SizedBox(height: 16),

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

            const FieldLabel('Contact number'),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: appInputDecoration(
                hint: '09XX XXX XXXX',
                icon: Icons.phone_outlined,
              ),
              validator: Validators.phone,
            ),
            const SizedBox(height: 16),

            const FieldLabel('Password'),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.next,
              decoration: appInputDecoration(
                hint: 'At least 8 characters',
                icon: Icons.lock_outline,
                suffix: eyeButton,
              ),
              validator: Validators.password,
            ),
            const SizedBox(height: 16),

            const FieldLabel('Confirm password'),
            TextFormField(
              controller: _confirm,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: appInputDecoration(
                hint: 'Type it again',
                icon: Icons.lock_outline,
              ),
              validator: (v) => Validators.confirmPassword(v, _password.text),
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
                  : const Text('Create account'),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Already have an account?',
                  style: TextStyle(color: AppColors.muted),
                ),
                TextButton(
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/login'),
                  child: const Text(
                    'Sign in',
                    style: TextStyle(
                      color: AppColors.redDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
