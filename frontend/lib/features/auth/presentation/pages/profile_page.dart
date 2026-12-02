import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_header.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_shell_scope.dart';
import '../../../../core/widgets/app_status_chip.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';

/// The signed-in administrator: name, email and role. Read-only by design: there is one
/// administrator role, no self-service registration and nothing secret is ever shown (no password,
/// no token). Accounts are provisioned by an operator (README, "Admin provisioning").
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.environment, required this.apiHost});

  /// `dev` or `prod`, from the build configuration.
  final String environment;

  /// The API's host only (never a full URL with credentials or paths).
  final String apiHost;

  @override
  Widget build(BuildContext context) {
    final scope = AppShellScope.maybeOf(context);
    final name = scope?.userName;

    return ResponsiveScaffold(
      title: 'Profile',
      section: ShellSection.profile,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final inset = ResponsiveContent.horizontalInset(constraints.maxWidth, maxWidth: AppSpacing.detailMaxWidth);
          final compact = Breakpoints.of(constraints.maxWidth).isCompact;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(inset, compact ? AppSpacing.lg : AppSpacing.xl + AppSpacing.sm, inset, AppSpacing.xxxl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppPageHeader(title: 'Profile', description: 'Your administrator account.', compact: compact),
              const SizedBox(height: AppSpacing.xl),
              AppCard(
                flat: true,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (name != null) AppAvatar(name: name, seed: name.length, size: 56),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name ?? 'Not signed in', key: const Key('profile-name'), style: AppTypography.sectionTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (scope?.userEmail != null) Text(scope!.userEmail!, key: const Key('profile-email'), style: AppTypography.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: AppSpacing.sm),
                        const AppStatusChip(label: 'Administrator', icon: Icons.verified_user_outlined, tone: AppChipTone.primary),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.xl),
                  const Divider(),
                  const SizedBox(height: AppSpacing.lg),
                  const AppSectionHeader(title: 'Access', description: 'Administrators have full access. There is a single role and no public registration.'),
                  const SizedBox(height: AppSpacing.lg),
                  _Fact(label: 'Environment', value: environment == 'prod' ? 'Production' : 'Development'),
                  const SizedBox(height: AppSpacing.md),
                  _Fact(label: 'API server', value: apiHost),
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(key: const Key('profile-sign-out'), label: 'Sign out', icon: Icons.logout_rounded, variant: AppButtonVariant.secondary, onPressed: scope?.onSignOut),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 120, child: Text(label, style: AppTypography.caption)),
        Expanded(child: Text(value, style: AppTypography.body)),
      ]);
}
