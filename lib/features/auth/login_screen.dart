import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/referral.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _referral = TextEditingController();
  bool _isRegister = false, _asDealer = false, _busy = false, _hide = true;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _referral]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    if (_isRegister && _name.text.trim().isEmpty) return 'Enter your name';
    if (_isRegister && _phone.text.trim().length < 10) {
      return 'Enter a valid phone number';
    }
    if (!_email.text.contains('@')) return 'Enter a valid email';
    if (_password.text.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) return showToast(context, problem);
    setState(() => _busy = true);
    final auth = ref.read(authServiceProvider);
    try {
      if (_isRegister) {
        await auth.register(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          phone: _phone.text.trim(),
          asDealer: _asDealer,
          referralCode: normalizeReferralCode(_referral.text),
        );
      } else {
        await auth.login(_email.text.trim(), _password.text);
      }
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Hero(),
                  const SizedBox(height: 28),
                  Text(
                    _isRegister ? 'Create your account' : 'Welcome back',
                    textAlign: TextAlign.center,
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isRegister
                        ? 'Shop purifiers and book service visits'
                        : 'Sign in to continue to AquaNest',
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  if (_isRegister) ...[
                    _field(_name, 'Full name', Icons.person_outline),
                    _field(
                      _phone,
                      'Phone',
                      Icons.phone_outlined,
                      keyboard: TextInputType.phone,
                    ),
                  ],
                  _field(
                    _email,
                    'Email address',
                    Icons.mail_outline,
                    keyboard: TextInputType.emailAddress,
                  ),
                  _field(
                    _password,
                    'Password',
                    Icons.lock_outline,
                    obscure: _hide,
                    suffix: IconButton(
                      icon: Icon(
                        _hide
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                    onSubmitted: (_) => _busy ? null : _submit(),
                  ),
                  if (_isRegister)
                    _field(
                      _referral,
                      'Referral code (optional)',
                      Icons.card_giftcard_outlined,
                      capitalize: true,
                    ),
                  if (_isRegister)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SwitchListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        secondary: const Icon(Icons.storefront_outlined),
                        title: const Text(
                          'Register as dealer',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text('Wholesale prices after approval'),
                        value: _asDealer,
                        onChanged: (v) => setState(() => _asDealer = v),
                      ),
                    ),
                  const SizedBox(height: 8),
                  BusyButton(
                    busy: _busy,
                    onPressed: _submit,
                    label: _isRegister ? 'Create account' : 'Sign in',
                  ),
                  const SizedBox(height: 12),
                  // Wrap, not Row: narrow phones and large text sizes
                  // would overflow.
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _isRegister ? 'Have an account?' : 'New to AquaNest?',
                        style: text.bodySmall?.copyWith(fontSize: 14),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _isRegister = !_isRegister),
                        child: Text(
                          _isRegister ? 'Sign in' : 'Create account',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    bool obscure = false,
    bool capitalize = false,
    Widget? suffix,
    ValueChanged<String>? onSubmitted,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      keyboardType: keyboard,
      obscureText: obscure,
      textCapitalization: capitalize
          ? TextCapitalization.characters
          : TextCapitalization.none,
      onSubmitted: onSubmitted,
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.done,
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
      ),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B3B4F), AppColors.accent],
        ),
      ),
      child: Stack(
        children: [
          Positioned(right: -30, top: -30, child: _bubble(140, 0.10)),
          Positioned(left: 24, bottom: -40, child: _bubble(110, 0.08)),
          Positioned(right: 40, bottom: 24, child: _bubble(36, 0.18)),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.water_drop,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'AquaNest',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pure water, delivered and serviced',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: alpha),
    ),
  );
}
