import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/utils/external_link.dart' as link;
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_header.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';

/// Where to find the interactive API documentation (Swagger UI) and the raw OpenAPI document.
/// The documentation is served by the backend; this screen only links to it. On the web it opens
/// in a new tab; elsewhere the link can be copied.
class ApiDocsPage extends StatelessWidget {
  const ApiDocsPage({super.key, required this.documentationUrl, required this.specificationUrl, this.openInNewTab = link.openInNewTab, this.canOpen});

  final String documentationUrl;
  final String specificationUrl;

  /// Overridable for tests.
  final bool Function(String url) openInNewTab;
  final bool? canOpen;

  Future<void> _copy(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) AppSnackbar.show(context, 'Link copied.', tone: AppSnackTone.success);
  }

  @override
  Widget build(BuildContext context) {
    final openable = canOpen ?? link.canOpenInNewTab;
    return ResponsiveScaffold(
      title: 'API documentation',
      section: ShellSection.apiDocs,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final inset = ResponsiveContent.horizontalInset(constraints.maxWidth, maxWidth: AppSpacing.detailMaxWidth);
          final compact = Breakpoints.of(constraints.maxWidth).isCompact;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(inset, compact ? AppSpacing.lg : AppSpacing.xl + AppSpacing.sm, inset, AppSpacing.xxxl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppPageHeader(title: 'API documentation', description: 'Every endpoint of the Employee Management API, with schemas and examples.', compact: compact),
              const SizedBox(height: AppSpacing.xl),
              _LinkCard(
                keyPrefix: 'swagger',
                icon: Icons.menu_book_rounded,
                title: 'Interactive documentation (Swagger UI)',
                description: 'Browse and try every request. Authorise with a bearer token (mobile) or the session cookie (web).',
                url: documentationUrl,
                openLabel: 'Open documentation',
                canOpen: openable,
                onOpen: () => openInNewTab(documentationUrl),
                onCopy: () => _copy(context, documentationUrl),
              ),
              const SizedBox(height: AppSpacing.lg),
              _LinkCard(
                keyPrefix: 'openapi',
                icon: Icons.data_object_rounded,
                title: 'OpenAPI document (JSON)',
                description: 'The machine-readable OpenAPI 3 specification, for client generators and API tools.',
                url: specificationUrl,
                openLabel: 'Open JSON',
                canOpen: openable,
                onOpen: () => openInNewTab(specificationUrl),
                onCopy: () => _copy(context, specificationUrl),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                flat: true,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const AppSectionHeader(icon: Icons.lock_outline_rounded, title: 'Authentication'),
                  const SizedBox(height: AppSpacing.md),
                  Text('Mobile apps sign in with a device name and receive a bearer token. Web sessions use a secure cookie with CSRF protection and never receive a token. There is no public registration.', style: AppTypography.secondary),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.keyPrefix, required this.icon, required this.title, required this.description, required this.url, required this.openLabel, required this.canOpen, required this.onOpen, required this.onCopy});

  final String keyPrefix;
  final IconData icon;
  final String title;
  final String description;
  final String url;
  final String openLabel;
  final bool canOpen;
  final VoidCallback onOpen;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => AppCard(
        flat: true,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppSectionHeader(icon: icon, title: title, description: description),
          const SizedBox(height: AppSpacing.lg),
          SelectableText(url, key: Key('$keyPrefix-url'), style: AppTypography.body),
          const SizedBox(height: AppSpacing.lg),
          Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
            if (canOpen) AppButton(key: Key('$keyPrefix-open'), label: openLabel, icon: Icons.open_in_new_rounded, onPressed: onOpen),
            AppButton(key: Key('$keyPrefix-copy'), label: 'Copy link', icon: Icons.copy_rounded, variant: AppButtonVariant.secondary, onPressed: onCopy),
          ]),
        ]),
      );
}
