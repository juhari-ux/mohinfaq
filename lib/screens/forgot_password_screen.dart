import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/brand_header.dart';

/// Lupa kata laluan dalam dua langkah: hantar kod ke e-mel, kemudian
/// masukkan kod dan kata laluan baharu. Kod (bukan pautan) dipakai supaya
/// ia berfungsi walaupun e-mel dibuka pada peranti lain.
///
/// Templat e-mel "Reset Password" di Supabase mesti mengandungi
/// `{{ .Token }}`. Pulang `true` selepas kata laluan ditukar (pengguna
/// kini log masuk).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});
  final String initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _emailCtrl = TextEditingController(text: widget.initialEmail);
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  bool _codeSent = false;

  /// Kod sudah sah dan sesi pemulihan dibuka; tinggal tukar kata laluan.
  /// Elak mengesahkan kod sekali lagi (kod hanya boleh dipakai sekali).
  bool _verified = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_codeSent && !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final err =
        await ref.read(authServiceProvider).sendPasswordReset(_emailCtrl.text);
    if (!mounted) return;
    final resend = _codeSent;
    setState(() {
      _busy = false;
      _error = err;
      if (err == null) _codeSent = true;
    });
    if (err == null && resend) AppSnack.success(context, 'Kod baharu dihantar');
  }

  Future<void> _resetPassword() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authServiceProvider);
    String? err;
    if (!_verified) {
      err = await auth.verifyResetCode(_emailCtrl.text, _codeCtrl.text);
      if (err == null) _verified = true;
    }
    err ??= await auth.updatePassword(_passCtrl.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) {
      AppSnack.success(context, 'Kata laluan ditukar. Anda kini log masuk.');
      Navigator.of(context).pop(true);
    }
  }

  void _changeEmail() {
    setState(() {
      _codeSent = false;
      _error = null;
      _codeCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Kata Laluan')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const BrandHeader(tagline: 'Set semula kata laluan'),
                      const SizedBox(height: 20),
                      if (!_codeSent) ..._emailStep() else ..._resetStep(),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : (_codeSent ? _resetPassword : _sendCode),
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_codeSent
                                ? 'Tukar Kata Laluan'
                                : 'Hantar Kod'),
                      ),
                      if (_codeSent && !_verified) ...[
                        TextButton(
                          onPressed: _busy ? null : _sendCode,
                          child: const Text('Tiada kod? Hantar semula'),
                        ),
                        TextButton(
                          onPressed: _busy ? null : _changeEmail,
                          child: const Text('Tukar e-mel'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _emailStep() => [
        const Text(
          'Masukkan e-mel akaun anda. Kami akan menghantar kod untuk menetapkan kata laluan baharu.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onFieldSubmitted: (_) => _busy ? null : _sendCode(),
          decoration: const InputDecoration(
            labelText: 'E-mel',
            border: OutlineInputBorder(),
          ),
          validator: (v) {
            final s = (v ?? '').trim();
            if (s.isEmpty) return 'E-mel diperlukan';
            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
              return 'Alamat e-mel tidak sah';
            }
            return null;
          },
        ),
      ];

  List<Widget> _resetStep() => [
        const Text(
          'Jika e-mel ini berdaftar, kod telah dihantar ke e-mel tersebut. '
          'Semak juga folder spam.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        // Baca sahaja, tetapi kekal dalam AutofillGroup sebagai nama pengguna:
        // tanpanya iOS menyimpan kata laluan baharu dengan kod sebagai
        // nama pengguna.
        TextFormField(
          controller: _emailCtrl,
          readOnly: true,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(
            labelText: 'E-mel',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _codeCtrl,
          enabled: !_verified,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          decoration: const InputDecoration(
            labelText: 'Kod dari e-mel',
            border: OutlineInputBorder(),
          ),
          validator: (v) {
            if (_verified) return null;
            final s = (v ?? '').trim();
            if (s.isEmpty) return 'Kod diperlukan';
            if (s.length < 6) return 'Kod tidak lengkap';
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _passCtrl,
          obscureText: _hide,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          decoration: InputDecoration(
            labelText: 'Kata laluan baharu',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              tooltip: _hide ? 'Tunjuk' : 'Sembunyi',
              onPressed: () => setState(() => _hide = !_hide),
              icon: Icon(_hide
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined),
            ),
          ),
          validator: (v) {
            if ((v ?? '').isEmpty) return 'Kata laluan diperlukan';
            if (v!.length < 6) {
              return 'Kata laluan terlalu pendek (minimum 6 aksara)';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _confirmCtrl,
          obscureText: _hide,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _busy ? null : _resetPassword(),
          decoration: const InputDecoration(
            labelText: 'Sahkan kata laluan baharu',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              v != _passCtrl.text ? 'Kata laluan tidak sepadan' : null,
        ),
      ];
}
