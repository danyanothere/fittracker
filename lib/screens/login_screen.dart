import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app_loader.dart';
import '../data/auth_api.dart';
import '../data/result.dart';
import '../theme.dart';
import '../utils/credentials.dart';
import '../widgets/mascot.dart';

// Вход и регистрация. Ошибка поля видна сразу после ухода с него,
// ошибка сервера остаётся на экране, пока её не исправят.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _hidden = true;
  bool _busy = false; // гасит двойное нажатие
  String? _serverError;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _name.dispose();
    super.dispose();
  }

  void _switchMode() {
    _formKey.currentState!.reset(); // убирает ошибки другого режима
    final (email, pass, name) = (_email.text, _pass.text, _name.text);
    setState(() {
      _register = !_register;
      _serverError = null;
    });
    // reset чистит и текст: набранное возвращаем
    _email.text = email;
    _pass.text = pass;
    _name.text = name;
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _serverError = null;
    });
    final auth = context.read<AuthApi>();
    final email = _email.text.trim();
    final result = _register
        ? await auth.register(email, _pass.text, _name.text.trim())
        : await auth.login(email, _pass.text);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        TextInput.finishAutofillContext(); // телефон предложит сохранить пароль
        context.read<AppLoader>().enter(); // данные именно этого аккаунта
        context.go('/today');
      case Err(:final msg):
        setState(() => _serverError = msg);
    }
  }

  void _changed(String _) => setState(() => _serverError = null);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final suggestion = emailSuggestion(_email.text);
    return AnnotatedRegion(
      value: overlayFor(Theme.of(context).brightness),
      child: Scaffold(
        body: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  // с клавиатурой Макс уходит, чтобы поля были видны целиком
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    height: typing
                        ? 0
                        : (MediaQuery.sizeOf(context).height * (_register ? 0.24 : 0.42))
                            .clamp(140, 420),
                    padding: EdgeInsets.only(top: typing ? 0 : 20),
                    child: const Center(child: Mascot(MascotPose.login)),
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Heading(_register ? 'Новый аккаунт' : 'С возвращением',
                            align: TextAlign.center, style: text.headlineMedium),
                        const SizedBox(height: 8),
                        Text('FitTrack подбирает тренировку на каждый день',
                            textAlign: TextAlign.center, style: TextStyle(color: context.c.muted)),
                        const SizedBox(height: 24),
                        if (_register) ...[
                          TextFormField(
                            key: const ValueKey('name'),
                            controller: _name,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            autovalidateMode: AutovalidateMode.onUnfocus,
                            maxLength: 60,
                            decoration: const InputDecoration(
                                labelText: 'Имя',
                                counterText: '',
                                prefixIcon: Icon(LucideIcons.userRound)),
                            validator: (v) =>
                                (v ?? '').trim().isEmpty ? 'Как тебя зовут?' : null,
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          key: const ValueKey('email'),
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          autovalidateMode: AutovalidateMode.onUnfocus,
                          onChanged: _changed,
                          decoration: const InputDecoration(
                              labelText: 'Почта', prefixIcon: Icon(LucideIcons.mail)),
                          validator: emailProblem,
                        ),
                        if (suggestion != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => setState(() => _email.text = suggestion),
                              child: Text('Исправить на $suggestion?'),
                            ),
                          ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('password'),
                          controller: _pass,
                          obscureText: _hidden,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          autofillHints: [
                            _register ? AutofillHints.newPassword : AutofillHints.password
                          ],
                          autovalidateMode: AutovalidateMode.onUnfocus,
                          onChanged: _changed,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Пароль',
                            prefixIcon: const Icon(LucideIcons.lock),
                            suffixIcon: IconButton(
                              tooltip: _hidden ? 'Показать пароль' : 'Скрыть пароль',
                              onPressed: () => setState(() => _hidden = !_hidden),
                              icon: Icon(_hidden
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff),
                            ),
                          ),
                          // старые аккаунты могут иметь короткий пароль: на входе правила не нужны
                          validator: (v) => _register
                              ? passwordProblem(v)
                              : (v ?? '').isEmpty
                                  ? 'Введи пароль'
                                  : null,
                        ),
                        if (!_register)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => context.push('/reset', extra: _email.text.trim()),
                              child: const Text('Не помнишь пароль?'),
                            ),
                          ),
                        if (_register) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            children: [
                              _Rule('$minPassword символов', _pass.text.length >= minPassword),
                              _Rule('буква', hasLetter(_pass.text)),
                              _Rule('цифра', hasDigit(_pass.text)),
                            ],
                          ),
                        ],
                        if (_serverError != null) ...[
                          const SizedBox(height: 16),
                          Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  Icon(LucideIcons.circleAlert,
                                      color: Theme.of(context).colorScheme.onErrorContainer),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(_serverError!,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onErrorContainer)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: CircularProgressIndicator(strokeWidth: 3))
                              : Text(_register ? 'Создать аккаунт' : 'Войти'),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: _busy ? null : _switchMode,
                          child: Text(_register ? 'Уже есть аккаунт' : 'Создать новый аккаунт'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  final String label;
  final bool ok;
  const _Rule(this.label, this.ok);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ok ? LucideIcons.circleCheck : LucideIcons.circle,
            size: 18, color: ok ? context.c.accent : context.c.muted),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: ok ? context.c.accent : context.c.muted)),
      ],
    );
  }
}
