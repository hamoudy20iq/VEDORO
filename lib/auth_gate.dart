import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart' show MainScreen, appLocale;
import 'app_localizations.dart';

const _accent = Color(0xFF9B6DFF);
const _background = Color(0xFF08080D);
final _supabase = Supabase.instance.client;

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (_supabase.auth.currentSession == null) return const AuthScreen();
        return const AuthenticatedHome();
      },
    );
  }
}

class AuthenticatedHome extends StatefulWidget {
  const AuthenticatedHome({super.key});

  @override
  State<AuthenticatedHome> createState() => _AuthenticatedHomeState();
}

class _AuthenticatedHomeState extends State<AuthenticatedHome> {
  @override
  void initState() {
    super.initState();
    _syncProfile();
  }

  Future<void> _syncProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    final metadata = user.userMetadata ?? {};
    final username = (metadata['username'] ?? '').toString().trim().toLowerCase();
    final displayName = (metadata['display_name'] ?? '').toString().trim();
    if (username.isEmpty) return;
    try {
      await _supabase.from('profiles').update({
        'username': username,
        if (displayName.isNotEmpty) 'display_name': displayName,
      }).eq('id', user.id);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => MainScreen();
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  bool _usePhone = false;
  bool _otpSent = false;
  bool _isSignup = true;
  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : const Color(0xFF292238),
      ),
    );
  }

  String _friendlyError(String message) {
    final value = message.toLowerCase();
    if (value.contains('already registered') || value.contains('already been registered')) {
      return 'هذا البريد مسجّل مسبقاً. جرّب تسجيل الدخول.';
    }
    if (value.contains('invalid login credentials')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    }
    if (value.contains('email not confirmed')) {
      return 'لازم تأكد بريدك الإلكتروني أولاً.';
    }
    if (value.contains('password')) {
      return 'كلمة المرور غير مقبولة. استخدم 8 أحرف أو أكثر.';
    }
    return message;
  }

  bool _isValidEmail(String value) {
    final email = value.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final email = _email.text.trim().toLowerCase();
      final password = _password.text;
      if (_isSignup) {
        final username = _username.text.trim().toLowerCase();
        final response = await _supabase.auth.signUp(
          email: email,
          password: password,
          data: {
            'username': username,
            'display_name': _username.text.trim(),
          },
        );
        if (response.session == null) {
          _message('تم إنشاء الطلب. افتح بريدك الإلكتروني وأكّد الحساب، وبعدها سجّل الدخول.');
        } else {
          _message('تم إنشاء حسابك بنجاح 💜');
        }
      } else {
        await _supabase.auth.signInWithPassword(email: email, password: password);
        _message('أهلاً بعودتك إلى VEDORO 💜');
      }
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إكمال العملية: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _normalizedPhone() {
    var value = _phone.text.trim().replaceAll(RegExp(r'[\\s()-]'), '');
    if (value.startsWith('00')) value = '+${value.substring(2)}';
    if (value.startsWith('0')) value = '+964${value.substring(1)}';
    if (RegExp(r'^7[0-9]{9}
    final email = _email.text.trim().toLowerCase();
    if (!_isValidEmail(email)) {
      _message('اكتب بريدك الإلكتروني الصحيح أولاً.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.resetPasswordForEmail(email);
      _message('إذا كان البريد مسجلاً، راح توصلك رسالة لاستعادة كلمة المرور.');
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إرسال رابط الاستعادة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    const Icon(Icons.play_circle_fill_rounded, color: _accent, size: 76),
                    const SizedBox(height: 12),
                    const Text('VEDORO', textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4)),
                    const SizedBox(height: 8),
                    const Text('مجتمعك. فيديوهاتك. لحظاتك.', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 15)),
                    const SizedBox(height: 38),
                    Text(_isSignup ? appTextForLanguage(appLocale.value.languageCode, 'signup') : appText(context, 'login'), textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : () => setState(() {
                            _usePhone = false;
                            _otpSent = false;
                          }),
                          icon: const Icon(Icons.email_outlined),
                          label: const Text('البريد الإلكتروني'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: !_usePhone ? _accent : Colors.white70,
                            side: BorderSide(color: !_usePhone ? _accent : Colors.white24),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : () => setState(() {
                            _usePhone = true;
                            _otpSent = false;
                          }),
                          icon: const Icon(Icons.phone_android_rounded),
                          label: const Text('رقم الهاتف'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _usePhone ? _accent : Colors.white70,
                            side: BorderSide(color: _usePhone ? _accent : Colors.white24),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    if (_usePhone) ...[
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: 'رقم الهاتف مع مفتاح الدولة',
                          hintText: '+9647XXXXXXXXX',
                          prefixIcon: const Icon(Icons.phone_iphone_rounded),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: .06),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (_otpSent) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _otp,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'رمز التحقق SMS',
                            prefixIcon: Icon(Icons.password_rounded),
                          ),
                        ),
                      ],
                    ] else ...[
                      if (_isSignup) ...[
                        _field(
                          controller: _username,
                          label: appText(context, 'username'),
                          icon: Icons.alternate_email,
                          validator: (value) {
                            final v = (value ?? '').trim();
                            if (v.length < 3 || v.length > 20) return 'الاسم من 3 إلى 20 حرفاً';
                            if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v)) {
                              return 'استخدم أحرف إنجليزية وأرقام وشرطة سفلية فقط';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                      ],
                      _field(
                        controller: _email,
                        label: appText(context, 'email'),
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) => !_isValidEmail(value ?? '')
                            ? 'أدخل بريداً إلكترونياً صحيحاً' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: _hidePassword,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: appText(context, 'password'),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _hidePassword = !_hidePassword),
                            icon: Icon(_hidePassword ? Icons.visibility_off : Icons.visibility),
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: .06),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: (value) => (value ?? '').length < 8
                            ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل' : null,
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _loading ? null : () {
                        if (_usePhone) {
                          _otpSent ? _verifyPhoneCode() : _sendPhoneCode();
                        } else {
                          _submit();
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _loading
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(
                              _usePhone
                                ? (_otpSent ? 'تأكيد الرمز والدخول' : 'إرسال رمز التحقق')
                                : (_isSignup ? appText(context, 'create_account') : appText(context, 'sign_in')),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                    ),
                    if (_usePhone && _otpSent)
                      TextButton(
                        onPressed: _loading ? null : _sendPhoneCode,
                        child: const Text('إعادة إرسال الرمز'),
                      ),
                    if (!_usePhone && !_isSignup)
                      TextButton(
                        onPressed: _loading ? null : _resetPassword,
                        child: Text(appText(context, 'forgot_password'), style: const TextStyle(color: Colors.white70)),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() {
                        _isSignup = !_isSignup;
                        _otpSent = false;
                      }),
                      child: Text(
                        _isSignup ? 'عندك حساب؟ سجّل دخولك' : 'ما عندك حساب؟ أنشئ حساب جديد',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .75)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(children: [
                      const Expanded(child: Divider(color: Colors.white24)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text('أو تابع باستخدام',
                          style: TextStyle(color: Colors.white.withValues(alpha: .55), fontSize: 12)),
                      ),
                      const Expanded(child: Divider(color: Colors.white24)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : () => _socialSignIn(OAuthProvider.google),
                          icon: const Icon(Icons.g_mobiledata_rounded, size: 27),
                          label: const Text('Google'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : () => _socialSignIn(OAuthProvider.facebook),
                          icon: const Icon(Icons.facebook_rounded, size: 22),
                          label: const Text('Facebook'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 30),
                    const Text('بالمتابعة أنت توافق على شروط استخدام VEDORO.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      validator: validator,
    );
  }
}
).hasMatch(value)) value = '+964$value';
    if (RegExp(r'^964[0-9]{10}
    final email = _email.text.trim().toLowerCase();
    if (!_isValidEmail(email)) {
      _message('اكتب بريدك الإلكتروني الصحيح أولاً.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.resetPasswordForEmail(email);
      _message('إذا كان البريد مسجلاً، راح توصلك رسالة لاستعادة كلمة المرور.');
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إرسال رابط الاستعادة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    const Icon(Icons.play_circle_fill_rounded, color: _accent, size: 76),
                    const SizedBox(height: 12),
                    const Text('VEDORO', textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4)),
                    const SizedBox(height: 8),
                    const Text('مجتمعك. فيديوهاتك. لحظاتك.', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 15)),
                    const SizedBox(height: 38),
                    Text(_isSignup ? appTextForLanguage(appLocale.value.languageCode, 'signup') : appText(context, 'login'), textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    if (_isSignup) ...[
                      _field(
                        controller: _username,
                        label: appText(context, 'username'),
                        icon: Icons.alternate_email,
                        validator: (value) {
                          final v = (value ?? '').trim();
                          if (v.length < 3 || v.length > 20) return 'الاسم من 3 إلى 20 حرفاً';
                          if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v)) {
                            return 'استخدم أحرف إنجليزية وأرقام وشرطة سفلية فقط';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    _field(
                      controller: _email,
                      label: appText(context, 'email'),
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) => !_isValidEmail(value ?? '')
                          ? 'أدخل بريداً إلكترونياً صحيحاً' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: appText(context, 'password'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(_hidePassword ? Icons.visibility_off : Icons.visibility),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: .06),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                      validator: (value) => (value ?? '').length < 8
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _loading
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignup ? appText(context, 'create_account') : appText(context, 'sign_in'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),
                    if (!_isSignup)
                      TextButton(
                        onPressed: _loading ? null : _resetPassword,
                        child: Text(appText(context, 'forgot_password'), style: TextStyle(color: Colors.white70)),
                      ),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() => _isSignup = !_isSignup),
                      child: Text(
                        _isSignup ? 'عندك حساب؟ سجّل دخولك' : 'ما عندك حساب؟ أنشئ حساب جديد',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .75)),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text('بالمتابعة أنت توافق على شروط استخدام VEDORO.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      validator: validator,
    );
  }
}
).hasMatch(value)) value = '+$value';
    return value;
  }

  Future<void> _sendPhoneCode() async {
    final phone = _normalizedPhone();
    if (!RegExp(r'^\\+[1-9][0-9]{7,14}
    final email = _email.text.trim().toLowerCase();
    if (!_isValidEmail(email)) {
      _message('اكتب بريدك الإلكتروني الصحيح أولاً.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.resetPasswordForEmail(email);
      _message('إذا كان البريد مسجلاً، راح توصلك رسالة لاستعادة كلمة المرور.');
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إرسال رابط الاستعادة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    const Icon(Icons.play_circle_fill_rounded, color: _accent, size: 76),
                    const SizedBox(height: 12),
                    const Text('VEDORO', textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4)),
                    const SizedBox(height: 8),
                    const Text('مجتمعك. فيديوهاتك. لحظاتك.', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 15)),
                    const SizedBox(height: 38),
                    Text(_isSignup ? appTextForLanguage(appLocale.value.languageCode, 'signup') : appText(context, 'login'), textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    if (_isSignup) ...[
                      _field(
                        controller: _username,
                        label: appText(context, 'username'),
                        icon: Icons.alternate_email,
                        validator: (value) {
                          final v = (value ?? '').trim();
                          if (v.length < 3 || v.length > 20) return 'الاسم من 3 إلى 20 حرفاً';
                          if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v)) {
                            return 'استخدم أحرف إنجليزية وأرقام وشرطة سفلية فقط';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    _field(
                      controller: _email,
                      label: appText(context, 'email'),
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) => !_isValidEmail(value ?? '')
                          ? 'أدخل بريداً إلكترونياً صحيحاً' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: appText(context, 'password'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(_hidePassword ? Icons.visibility_off : Icons.visibility),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: .06),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                      validator: (value) => (value ?? '').length < 8
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _loading
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignup ? appText(context, 'create_account') : appText(context, 'sign_in'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),
                    if (!_isSignup)
                      TextButton(
                        onPressed: _loading ? null : _resetPassword,
                        child: Text(appText(context, 'forgot_password'), style: TextStyle(color: Colors.white70)),
                      ),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() => _isSignup = !_isSignup),
                      child: Text(
                        _isSignup ? 'عندك حساب؟ سجّل دخولك' : 'ما عندك حساب؟ أنشئ حساب جديد',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .75)),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text('بالمتابعة أنت توافق على شروط استخدام VEDORO.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      validator: validator,
    );
  }
}
).hasMatch(phone)) {
      _message('أدخل رقم الهاتف مع مفتاح الدولة، مثال: +9647XXXXXXXXX', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.signInWithOtp(
        phone: phone,
        shouldCreateUser: _isSignup,
        data: _isSignup ? {'display_name': 'مستخدم VEDORO'} : null,
      );
      if (mounted) {
        setState(() => _otpSent = true);
        _message('أرسلنا رمز التحقق إلى $phone');
      }
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إرسال رمز الهاتف: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyPhoneCode() async {
    final phone = _normalizedPhone();
    final token = _otp.text.trim();
    if (!RegExp(r'^[0-9]{6}
    final email = _email.text.trim().toLowerCase();
    if (!_isValidEmail(email)) {
      _message('اكتب بريدك الإلكتروني الصحيح أولاً.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.resetPasswordForEmail(email);
      _message('إذا كان البريد مسجلاً، راح توصلك رسالة لاستعادة كلمة المرور.');
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إرسال رابط الاستعادة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    const Icon(Icons.play_circle_fill_rounded, color: _accent, size: 76),
                    const SizedBox(height: 12),
                    const Text('VEDORO', textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4)),
                    const SizedBox(height: 8),
                    const Text('مجتمعك. فيديوهاتك. لحظاتك.', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 15)),
                    const SizedBox(height: 38),
                    Text(_isSignup ? appTextForLanguage(appLocale.value.languageCode, 'signup') : appText(context, 'login'), textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    if (_isSignup) ...[
                      _field(
                        controller: _username,
                        label: appText(context, 'username'),
                        icon: Icons.alternate_email,
                        validator: (value) {
                          final v = (value ?? '').trim();
                          if (v.length < 3 || v.length > 20) return 'الاسم من 3 إلى 20 حرفاً';
                          if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v)) {
                            return 'استخدم أحرف إنجليزية وأرقام وشرطة سفلية فقط';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    _field(
                      controller: _email,
                      label: appText(context, 'email'),
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) => !_isValidEmail(value ?? '')
                          ? 'أدخل بريداً إلكترونياً صحيحاً' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: appText(context, 'password'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(_hidePassword ? Icons.visibility_off : Icons.visibility),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: .06),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                      validator: (value) => (value ?? '').length < 8
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _loading
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignup ? appText(context, 'create_account') : appText(context, 'sign_in'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),
                    if (!_isSignup)
                      TextButton(
                        onPressed: _loading ? null : _resetPassword,
                        child: Text(appText(context, 'forgot_password'), style: TextStyle(color: Colors.white70)),
                      ),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() => _isSignup = !_isSignup),
                      child: Text(
                        _isSignup ? 'عندك حساب؟ سجّل دخولك' : 'ما عندك حساب؟ أنشئ حساب جديد',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .75)),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text('بالمتابعة أنت توافق على شروط استخدام VEDORO.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      validator: validator,
    );
  }
}
).hasMatch(token)) {
      _message('أدخل رمز التحقق المكوّن من 6 أرقام', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.verifyOTP(
        phone: phone,
        token: token,
        type: OtpType.sms,
      );
      _message('تم تسجيل الدخول إلى VEDORO بنجاح 💜');
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر التحقق من الرمز: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _socialSignIn(OAuthProvider provider) async {
    setState(() => _loading = true);
    try {
      await _supabase.auth.signInWithOAuth(
        provider,
        redirectTo: 'com.example.vedoro://login-callback/',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر بدء تسجيل الدخول: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim().toLowerCase();
    if (!_isValidEmail(email)) {
      _message('اكتب بريدك الإلكتروني الصحيح أولاً.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await _supabase.auth.resetPasswordForEmail(email);
      _message('إذا كان البريد مسجلاً، راح توصلك رسالة لاستعادة كلمة المرور.');
    } on AuthException catch (e) {
      _message(_friendlyError(e.message), error: true);
    } catch (e) {
      _message('تعذر إرسال رابط الاستعادة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    const Icon(Icons.play_circle_fill_rounded, color: _accent, size: 76),
                    const SizedBox(height: 12),
                    const Text('VEDORO', textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4)),
                    const SizedBox(height: 8),
                    const Text('مجتمعك. فيديوهاتك. لحظاتك.', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 15)),
                    const SizedBox(height: 38),
                    Text(_isSignup ? appTextForLanguage(appLocale.value.languageCode, 'signup') : appText(context, 'login'), textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    if (_isSignup) ...[
                      _field(
                        controller: _username,
                        label: appText(context, 'username'),
                        icon: Icons.alternate_email,
                        validator: (value) {
                          final v = (value ?? '').trim();
                          if (v.length < 3 || v.length > 20) return 'الاسم من 3 إلى 20 حرفاً';
                          if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v)) {
                            return 'استخدم أحرف إنجليزية وأرقام وشرطة سفلية فقط';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    _field(
                      controller: _email,
                      label: appText(context, 'email'),
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) => !_isValidEmail(value ?? '')
                          ? 'أدخل بريداً إلكترونياً صحيحاً' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: appText(context, 'password'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(_hidePassword ? Icons.visibility_off : Icons.visibility),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: .06),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                      validator: (value) => (value ?? '').length < 8
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _loading
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignup ? appText(context, 'create_account') : appText(context, 'sign_in'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),
                    if (!_isSignup)
                      TextButton(
                        onPressed: _loading ? null : _resetPassword,
                        child: Text(appText(context, 'forgot_password'), style: TextStyle(color: Colors.white70)),
                      ),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() => _isSignup = !_isSignup),
                      child: Text(
                        _isSignup ? 'عندك حساب؟ سجّل دخولك' : 'ما عندك حساب؟ أنشئ حساب جديد',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .75)),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text('بالمتابعة أنت توافق على شروط استخدام VEDORO.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      validator: validator,
    );
  }
}
