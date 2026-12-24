import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const SignInScreen({super.key}) extends StatefulWidget {
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState() extends State<SignInScreen> {
  final form = GlobalKey<FormState>();
  String email = '';

  Future<void> signIn() async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    showGlassToast(
      context: context,
      toast: GlassToast(title: Text('Welcome back, $email')),
    );
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(title: Text('Sign In')),
    child: Form(
      key: form,
      child: Builder(
        builder: (context) => ListView(
          padding: MediaQuery.paddingOf(context) + const EdgeInsets.all(16),
          children: [
            GlassTextField(
              placeholder: 'Email',
              keyboardType: .emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) => v.contains('@') ? null : 'Enter your email',
              onSaved: (v) => email = v,
            ),
            const SizedBox(height: 12),
            GlassTextField(
              placeholder: 'Password',
              obscureText: true,
              validator: (v) => v.length < 8 ? 'At least 8 characters' : null,
            ),
            const SizedBox(height: 24),
            GlassButton.prominent(
              awaitsOnPressed: true,
              onPressed: signIn,
              child: const Text('Sign In'),
            ),
            GlassButton.plain(
              onPressed: () {},
              child: const Text('Forgot password?'),
            ),
          ],
        ),
      ),
    ),
  );
}
