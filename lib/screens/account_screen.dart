import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/profile_model.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/section_card.dart';

// Имя и фото.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  Uint8List? _photo;
  bool _filled = false;
  bool _busy = false;
  String? _error;

  // после обновления страницы в браузере аккаунт приходит позже экрана
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = context.watch<ProfileModel>().account;
    if (_filled || account == null) return;
    _filled = true;
    _name.text = account.name;
    _photo = account.avatar;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final photo = await pickAvatar();
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (e) {
      debugPrint('Фото: $e');
      if (mounted) showMessage(context, 'Это фото не открылось, попробуй другое');
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Напиши имя');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<ProfileModel>().saveAccount(name, _photo);
    if (!mounted) return;
    setState(() => _busy = false);
    error == null ? context.pop() : showMessage(context, error);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Heading('Имя и фото')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            Center(
              child: Semantics(
                button: true,
                label: 'Выбрать фото',
                child: GestureDetector(
                  onTap: _pick,
                  child: Avatar(name: _name.text, photo: _photo, radius: 64),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                  onPressed: _pick,
                  child: Text(_photo == null ? 'Добавить фото' : 'Выбрать другое')),
            ),
            if (_photo != null)
              Center(
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: context.c.muted),
                  onPressed: () => setState(() => _photo = null),
                  child: const Text('Убрать фото'),
                ),
              ),
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              maxLength: 50,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Имя', errorText: _error),
              onChanged: (_) => setState(() => _error = null),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              onPressed: _busy || !_filled ? null : _save,
              child: Text(_busy ? 'Сохраняем' : 'Сохранить'),
            ),
          ),
        ),
      );
}
