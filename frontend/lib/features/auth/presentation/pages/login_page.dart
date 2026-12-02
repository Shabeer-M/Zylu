import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_animations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_banner.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../bloc/auth/auth_bloc.dart';
import '../bloc/login/login_bloc.dart';

/// FF-01: email + password with validation, error display and a loading state. A calm, centred
/// card on large screens; the full width on phones.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<LoginBloc>().add(LoginSubmitted(email: _email.text, password: _password.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final notice = authState is Unauthenticated ? authState.message : null;

    return Scaffold(
      backgroundColor: AppColors.backgroundSecondary,
      body: BlocConsumer<LoginBloc, LoginState>(
        listener: (context, state) {
          if (state.status == LoginStatus.success && state.user != null) {
            context.read<AuthBloc>().add(AuthLoggedIn(state.user!));
          }
        },
        builder: (context, state) {
          final submitting = state.status == LoginStatus.submitting;
          final failure = state.status == LoginStatus.failure ? state.failure : null;

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 600;
              return SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(wide ? AppSpacing.xl : AppSpacing.lg),
                    child: _Entrance(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppSpacing.authCardWidth),
                        child: Container(
                          padding: EdgeInsets.all(wide ? AppSpacing.xxl : AppSpacing.xs),
                          decoration: wide
                              ? BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.xlAll, border: Border.all(color: AppColors.border), boxShadow: AppShadows.card)
                              : null,
                          child: Form(
                            key: _formKey,
                            child: AutofillGroup(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(14)),
                                    child: const Icon(Icons.groups_rounded, color: AppColors.textOnPrimary, size: 26),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xl),
                                Semantics(header: true, child: Text('Welcome back', style: AppTypography.pageTitle)),
                                const SizedBox(height: AppSpacing.xs + 2),
                                Text('Sign in to manage your employee directory.', style: AppTypography.secondary),
                                const SizedBox(height: AppSpacing.xl),
                                if (failure != null) ...[AppBanner(tone: AppBannerTone.error, message: failure.message), const SizedBox(height: AppSpacing.lg)]
                                else if (notice != null) ...[AppBanner(message: notice), const SizedBox(height: AppSpacing.lg)],
                                AppTextField(
                                  key: const Key('login-email'),
                                  label: 'Email',
                                  hint: 'you@company.com',
                                  controller: _email,
                                  enabled: !submitting,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  prefixIcon: Icons.mail_outline_rounded,
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
                                    if (text.isEmpty) return 'Enter your email';
                                    if (!_emailPattern.hasMatch(text)) return 'Enter a valid email address';
                                    return null;
                                  },
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                AppTextField(
                                  key: const Key('login-password'),
                                  label: 'Password',
                                  hint: '••••••••',
                                  controller: _password,
                                  enabled: !submitting,
                                  obscureText: _obscure,
                                  autofillHints: const [AutofillHints.password],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  prefixIcon: Icons.lock_outline_rounded,
                                  suffix: IconButton(
                                    tooltip: _obscure ? 'Show password' : 'Hide password',
                                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                  ),
                                  validator: (value) => (value == null || value.isEmpty) ? 'Enter your password' : null,
                                ),
                                const SizedBox(height: AppSpacing.xl),
                                AppButton(key: const Key('login-submit'), label: submitting ? 'Signing in…' : 'Sign in', expand: true, isLoading: submitting, onPressed: _submit),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// The login card's one-time entrance: a short fade and rise.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppAnimations.of(context, AppAnimations.entrance),
        curve: AppAnimations.emphasized,
        builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: child)),
        child: child,
      );
}
