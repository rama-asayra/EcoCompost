import 'package:flutter/material.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/flow_layout.dart';
import '../../core/design_system/flow_art.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../domain/auth.dart';
import '../../l10n/eco_localizations.dart';
import 'authentication_controller.dart';

enum _AuthPage { login, signup, reset, resetPreview }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.controller,
    required this.languageAction,
    required this.demoEmail,
    required this.demoPassword,
  });

  final AuthenticationController controller;
  final Widget languageAction;
  final String demoEmail, demoPassword;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  _AuthPage _page = _AuthPage.login;
  AuthFailure? _error;
  bool _resetting = false;

  bool get _busy => _resetting || widget.controller.state is Authenticating;

  void _show(_AuthPage page) {
    FocusScope.of(context).unfocus();
    _form.currentState?.reset();
    _password.clear();
    _confirmation.clear();
    setState(() {
      _page = page;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final controller = widget.controller;
    if (_page == _AuthPage.reset) {
      setState(() => _resetting = true);
      try {
        await controller.requestPasswordReset(_email.text.trim());
        if (mounted) _show(_AuthPage.resetPreview);
      } catch (_) {
        if (mounted) setState(() => _error = AuthFailure.storageUnavailable);
      } finally {
        if (mounted) setState(() => _resetting = false);
      }
      return;
    }
    if (_page == _AuthPage.signup) {
      await controller.register(_name.text, _email.text, _password.text);
    } else {
      await controller.login(_email.text, _password.text);
    }
    if (controller.state case AuthenticationFailed(
      :final reason,
    ) when mounted) {
      _password.clear();
      _confirmation.clear();
      setState(() => _error = reason);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final signup = _page == _AuthPage.signup;
    final login = _page == _AuthPage.login;
    final reset = _page == _AuthPage.reset;
    final preview = _page == _AuthPage.resetPreview;
    final title = switch (_page) {
      _AuthPage.login => s.signIn,
      _AuthPage.signup => s.signUp,
      _AuthPage.reset => s.forgotPassword,
      _AuthPage.resetPreview =>
        widget.demoEmail.isNotEmpty
            ? s.resetPreviewTitle
            : s.firebaseResetTitle,
    };
    final state = widget.controller.state;
    final failure =
        _error ??
        (state is AuthenticationFailed &&
                state.reason == AuthFailure.storageUnavailable
            ? state.reason
            : null);
    final error = switch (failure) {
      AuthFailure.invalidCredentials => s.invalidCredentials,
      AuthFailure.duplicateAccount => s.duplicateAccount,
      AuthFailure.accountLimit => s.accountLimit,
      AuthFailure.storageUnavailable => s.storageUnavailable,
      null => state is SignedOut && state.expired ? s.sessionExpired : null,
    };

    return EcoFlowLayout(
      title: s.appName,
      actions: [widget.languageAction],
      child: Form(
        key: _form,
        child: EcoFlowCard(
          children: [
            if (reset || preview)
              EcoFlowArt(reset ? EcoScene.recovery : EcoScene.mailbox)
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CircleAvatar(
                  radius: 34,
                  backgroundColor: EcoColors.sage,
                  foregroundColor: EcoColors.forest,
                  child: const EcoBrandMark(),
                ),
              ),
            Text(login ? s.welcomeBack : title, style: EcoType.screenTitle),
            if (error != null)
              EcoErrorState(title: s.errorTitle, message: error),
            if (login) Text(s.tagline, style: EcoType.body),
            if (signup && widget.demoEmail.isNotEmpty) Text(s.demoEmailHint),
            if (reset)
              Text(
                widget.demoEmail.isNotEmpty
                    ? s.resetDetail
                    : s.firebaseResetDetail,
              ),
            if (preview)
              Text(
                widget.demoEmail.isNotEmpty
                    ? s.resetPreviewDetail
                    : s.firebaseResetConfirmation,
              ),
            if (signup)
              TextFormField(
                key: const ValueKey('signup-name'),
                controller: _name,
                enabled: !_busy,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: s.fullName,
                  prefixIcon: const Icon(Icons.person_outline),
                  counterText: '',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? s.requiredField
                    : null,
              ),
            if (!preview)
              TextFormField(
                key: const ValueKey('auth-email'),
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                textInputAction: reset
                    ? TextInputAction.done
                    : TextInputAction.next,
                onFieldSubmitted: reset ? (_) => _submit() : null,
                maxLength: 254,
                decoration: InputDecoration(
                  labelText: s.emailAddress,
                  prefixIcon: const Icon(Icons.mail_outline),
                  counterText: '',
                ),
                validator: (value) =>
                    RegExp(
                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                    ).hasMatch(value?.trim() ?? '')
                    ? null
                    : s.invalidEmail,
              ),
            if (login || signup)
              EcoPasswordField(
                key: const ValueKey('auth-password'),
                controller: _password,
                enabled: !_busy,
                label: s.passwordLabel,
                showLabel: s.showPassword,
                hideLabel: s.hidePassword,
                validator: (value) {
                  if (value == null || value.isEmpty) return s.requiredField;
                  if (signup && value.length < 8) return s.shortPassword;
                  if (value.length > 256) return s.maxPassword;
                  return null;
                },
                onSubmitted: login ? _submit : null,
              ),
            if (signup)
              EcoPasswordField(
                key: const ValueKey('auth-confirmation'),
                controller: _confirmation,
                enabled: !_busy,
                label: s.confirmPassword,
                showLabel: s.showPassword,
                hideLabel: s.hidePassword,
                validator: (value) =>
                    value == _password.text ? null : s.passwordsDiffer,
                onSubmitted: _submit,
              ),
            if (signup)
              ValueListenableBuilder(
                valueListenable: _password,
                builder: (context, value, _) => Text(
                  value.text.length < 8
                      ? s.shortPassword
                      : value.text.length > 256
                      ? s.maxPassword
                      : s.passwordReady,
                  style: EcoType.caption,
                ),
              ),
            if (login)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _busy ? null : () => _show(_AuthPage.reset),
                  child: Text(s.forgotPassword),
                ),
              ),
            if (_busy) EcoLoadingState(label: s.authWorking),
            if (!preview)
              EcoPrimaryButton(
                label: reset ? s.resetRequest : title,
                onPressed: _busy ? null : _submit,
              ),
            if (login) ...[
              EcoSecondaryButton(
                label: s.signUp,
                onPressed: _busy ? null : () => _show(_AuthPage.signup),
              ),
              if (widget.demoEmail.isNotEmpty)
                EcoCard(
                  child: EcoFlowCard(
                    children: [
                      EcoSectionHeader(
                        title: s.demoAuthentication,
                        subtitle: s.demoAuthDetail,
                      ),
                      EcoSecondaryButton(
                        label: s.useDemoAccount,
                        onPressed: _busy
                            ? null
                            : () {
                                _email.text = widget.demoEmail;
                                _password.text = widget.demoPassword;
                              },
                      ),
                    ],
                  ),
                ),
            ] else
              EcoPrimaryButton(
                label: s.signIn,
                onPressed: _busy ? null : () => _show(_AuthPage.login),
              ),
          ],
        ),
      ),
    );
  }
}
