import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../app_loader.dart';
import '../data/auth_api.dart';
import '../data/result.dart';
import '../theme.dart';
import '../utils/credentials.dart';

// Новый пароль в два шага: почта, затем код из письма.
class ResetPasswordScreen extends StatefulWidget {
  final String email;
  const ResetPasswordScreen({super.key, this.email = ''});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _pass = TextEditingController();
  bool _sent = false;
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthApi>();
    final email = _email.text.trim();
    final result = _sent
        ? await auth.resetPassword(email, _code.text, _pass.text)
        : await auth.forgotPassword(email);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Err(:final msg):
        setState(() => _error = msg);
      case Ok() when !_sent:
        setState(() => _sent = true);
      case Ok():
        TextInput.finishAutofillContext();
        context.read<AppLoader>().enter();
        context.go('/today');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Heading('Новый пароль')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              _sent
                  ? 'Если аккаунт ${_email.text.trim()} есть, на почту придёт код из 6 цифр. '
                      'Он действует 15 минут.'
                  : 'Пришлём код на почту твоего аккаунта.',
              style: TextStyle(color: context.c.muted),
            ),
            const SizedBox(height: 24),
            if (!_sent)
              TextFormField(
                key: const ValueKey('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration:
                    const InputDecoration(labelText: 'Почта', prefixIcon: Icon(LucideIcons.mail)),
                validator: emailProblem,
                onFieldSubmitted: (_) => _submit(),
              )
            else ...[
              TextFormField(
                key: const ValueKey('code'),
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                    labelText: 'Код из письма', prefixIcon: Icon(LucideIcons.keyRound)),
                validator: (v) => (v ?? '').length == 6 ? null : 'В коде 6 цифр',
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('password'),
                controller: _pass,
                obscureText: _hidden,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'Новый пароль',
                  helperText: 'От $minPassword символов, буквы и цифры',
                  prefixIcon: const Icon(LucideIcons.lock),
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Показать пароль' : 'Скрыть пароль',
                    onPressed: () => setState(() => _hidden = !_hidden),
                    icon: Icon(_hidden ? LucideIcons.eye : LucideIcons.eyeOff),
                  ),
                ),
                validator: passwordProblem,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(_error!,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_sent ? 'Сменить пароль' : 'Получить код'),
            ),
            if (_sent)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _sent = false;
                          _error = null;
                          _code.clear();
                        }),
                child: const Text('Код не пришёл'),
              ),
          ],
        ),
      ),
    );
  }
}
