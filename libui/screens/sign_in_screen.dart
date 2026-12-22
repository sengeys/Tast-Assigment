import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/app_text_field.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSigningIn = false;
  bool _isSendingReset = false;
  bool _obscurePassword = true;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isSigningIn || _isSendingReset) return;
    setState(() {
      _isSigningIn = true;
      _error = null;
      _notice = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.code) {
          'invalid-email' => 'អ៊ីមែលមិនត្រឹមត្រូវទេ។',
          'user-not-found' ||
          'wrong-password' ||
          'invalid-credential' =>
            'អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវទេ។',
          'too-many-requests' => 'សូមព្យាយាមម្ដងទៀតនៅពេលក្រោយ។',
          'network-request-failed' => 'សូមពិនិត្យការតភ្ជាប់អ៊ីនធឺណិត។',
          _ => 'មិនអាចចូលបានទេ៖ ${error.message ?? error.code}',
        };
      });
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    if (_isSigningIn || _isSendingReset) return;
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _error = 'សូមបញ្ចូលអ៊ីមែលជាមុនសិន។';
        _notice = null;
      });
      return;
    }

    setState(() {
      _isSendingReset = true;
      _error = null;
      _notice = null;
    });
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      setState(() {
        _notice =
            'បើអ៊ីមែលនេះមានគណនី សូមពិនិត្យប្រអប់សំបុត្រដើម្បីកំណត់ពាក្យសម្ងាត់ឡើងវិញ។';
      });
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == 'user-not-found') {
          _notice =
              'បើអ៊ីមែលនេះមានគណនី សូមពិនិត្យប្រអប់សំបុត្រដើម្បីកំណត់ពាក្យសម្ងាត់ឡើងវិញ។';
        } else {
          _error = switch (error.code) {
            'invalid-email' => 'អ៊ីមែលមិនត្រឹមត្រូវទេ។',
            'too-many-requests' => 'សូមព្យាយាមម្ដងទៀតនៅពេលក្រោយ។',
            'network-request-failed' => 'សូមពិនិត្យការតភ្ជាប់អ៊ីនធឺណិត។',
            _ => 'មិនអាចផ្ញើតំណកំណត់ពាក្យសម្ងាត់បានទេ៖ '
                '${error.message ?? error.code}',
          };
        }
      });
    } finally {
      if (mounted) setState(() => _isSendingReset = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final enabledInputBorder = inputBorder.copyWith(
      borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
    );
    final focusedInputBorder = inputBorder.copyWith(
      borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
    );
    final signInTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'NotoSansKhmer'),
      primaryTextTheme:
          theme.primaryTextTheme.apply(fontFamily: 'NotoSansKhmer'),
    );

    return Theme(
      data: signInTheme,
      child: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.cloud, size: 56),
                  const SizedBox(height: 16),
                  Text(
                    'ចូលប្រើកម្មវិធី',
                    textAlign: TextAlign.center,
                    style: signInTheme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ក្រោយចូល និងធ្វើសមកាលកម្មលើកដំបូង អ្នកអាចប្រើទិន្នន័យដែលបានរក្សាទុកពេល Offline បាន។',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  AppTextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      labelText: 'អ៊ីមែល',
                      border: inputBorder,
                      enabledBorder: enabledInputBorder,
                      focusedBorder: focusedInputBorder,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _isSigningIn ? null : _signIn(),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      labelText: 'ពាក្យសម្ងាត់',
                      border: inputBorder,
                      enabledBorder: enabledInputBorder,
                      focusedBorder: focusedInputBorder,
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'បង្ហាញពាក្យសម្ងាត់'
                            : 'លាក់ពាក្យសម្ងាត់',
                        color: signInTheme.colorScheme.onSurfaceVariant,
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: _isSigningIn || _isSendingReset
                          ? null
                          : _sendPasswordReset,
                      child: _isSendingReset
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('ភ្លេចពាក្យសម្ងាត់?'),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: signInTheme.colorScheme.error),
                    ),
                  ],
                  if (_notice != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _notice!,
                      style: TextStyle(color: signInTheme.colorScheme.primary),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: signInTheme.colorScheme.primary,
                      foregroundColor: signInTheme.colorScheme.onPrimary,
                      disabledBackgroundColor: signInTheme.colorScheme.onSurface
                          .withValues(alpha: 0.12),
                      disabledForegroundColor: signInTheme.colorScheme.onSurface
                          .withValues(alpha: 0.38),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _isSigningIn || _isSendingReset ? null : _signIn,
                    child: _isSigningIn
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: signInTheme.colorScheme.primary,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('ចូល'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
