import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../routing/routes.dart';
import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../theme/breakpoints.dart';
import 'app_avatar.dart';
import 'app_button.dart';
import 'app_shell_scope.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon, this.route, this.section, {this.railLabel});

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
  final ShellSection section;

  /// A shorter label for the 88 dp rail.
  final String? railLabel;
}

/// The top-level areas of the app; the scaffold highlights the one the page belongs to.
enum ShellSection { dashboard, employees, departments, apiDocs, profile }

const _dashboard = _Destination('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, Routes.dashboard, ShellSection.dashboard);
const _employees = _Destination('Employees', Icons.groups_outlined, Icons.groups_rounded, Routes.employees, ShellSection.employees);
const _departments = _Destination('Departments', Icons.apartment_outlined, Icons.apartment_rounded, Routes.departments, ShellSection.departments);
const _apiDocs = _Destination('API documentation', Icons.menu_book_outlined, Icons.menu_book_rounded, Routes.apiDocs, ShellSection.apiDocs, railLabel: 'API docs');
const _profile = _Destination('Profile', Icons.person_outline_rounded, Icons.person_rounded, Routes.profile, ShellSection.profile);

/// Sidebar and rail: everything. The compact bottom bar keeps the four daily areas; API
/// documentation lives in the account menu there.
const _menuDestinations = [_dashboard, _employees, _departments];
const _helpDestinations = [_apiDocs, _profile];
const _bottomBarDestinations = [_dashboard, _employees, _departments, _profile];

/// The application chrome, adapted to the window:
/// * compact (< 600 dp): a top bar with the page title, back button and account menu;
/// * medium (600–1023 dp): a slim navigation rail;
/// * expanded (≥ 1024 dp): a sidebar with brand, navigation and the signed-in user.
/// One implementation; only the surrounding navigation changes.
class ResponsiveScaffold extends StatelessWidget {
  const ResponsiveScaffold({
    super.key,
    required this.title,
    required this.body,
    this.section = ShellSection.employees,
    this.showBack = false,
    this.onBack,
    this.backLabel = 'Employees',
    this.compactActions = const [],
    this.compactFloatingActionButton,
  });

  /// Shown in the top bar on compact screens.
  final String title;
  final Widget body;

  /// Which navigation entry is highlighted.
  final ShellSection section;

  /// Sub-pages (details, forms) show a way back.
  final bool showBack;
  final VoidCallback? onBack;
  final String backLabel;
  final List<Widget> compactActions;
  final Widget? compactFloatingActionButton;

  void _back(BuildContext context) {
    if (onBack != null) {
      onBack!();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(_sectionRoute(section));
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = Breakpoints.of(constraints.maxWidth);
          final content = size.isCompact
              ? body
              : Column(children: [
                  if (showBack) _BackBar(label: backLabel, onPressed: () => _back(context)),
                  Expanded(child: body),
                ]);

          return Scaffold(
            backgroundColor: AppColors.backgroundSecondary,
            appBar: size.isCompact
                ? _CompactTopBar(title: title, showBack: showBack, onBack: () => _back(context), actions: compactActions)
                : null,
            floatingActionButton: size.isCompact ? compactFloatingActionButton : null,
            // Top-level pages on a phone get a bottom bar; sub-pages (details, forms) do not.
            bottomNavigationBar: size.isCompact && !showBack ? _BottomBar(section: section) : null,
            body: size.isCompact
                ? content
                : Row(children: [
                    size.isExpanded ? _Sidebar(section: section) : _Rail(section: section),
                    Expanded(child: content),
                  ]),
          );
        },
      );
}

String _sectionRoute(ShellSection section) => switch (section) {
      ShellSection.dashboard => Routes.dashboard,
      ShellSection.employees => Routes.employees,
      ShellSection.departments => Routes.departments,
      ShellSection.apiDocs => Routes.apiDocs,
      ShellSection.profile => Routes.profile,
    };

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.section});

  final ShellSection section;

  @override
  Widget build(BuildContext context) {
    final selected = _bottomBarDestinations.indexWhere((d) => d.section == section);
    return NavigationBar(
      selectedIndex: selected < 0 ? 0 : selected,
      // An area outside the bar (API documentation) keeps the bar neutral rather than lying.
      indicatorColor: selected < 0 ? Colors.transparent : null,
      onDestinationSelected: (i) => context.go(_bottomBarDestinations[i].route),
      destinations: [
        for (final d in _bottomBarDestinations) NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label, tooltip: d.label),
      ],
    );
  }
}

class _CompactTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _CompactTopBar({required this.title, required this.showBack, required this.onBack, required this.actions});

  final String title;
  final bool showBack;
  final VoidCallback onBack;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.topBarHeight + 1);

  @override
  Widget build(BuildContext context) => AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: AppSpacing.topBarHeight,
        leading: showBack ? IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: onBack) : null,
        titleSpacing: showBack ? 0 : AppSpacing.lg,
        title: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
        actions: [...actions, const _AccountMenu(), const SizedBox(width: AppSpacing.xs)],
        bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider()),
      );
}

class _BackBar extends StatelessWidget {
  const _BackBar({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, 0),
        child: Align(alignment: Alignment.centerLeft, child: AppButton(label: label, icon: Icons.arrow_back_rounded, variant: AppButtonVariant.ghost, compact: true, onPressed: onPressed)),
      );
}

class _Brand extends StatelessWidget {
  const _Brand({this.showName = true});

  final bool showName;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: showName ? MainAxisSize.max : MainAxisSize.min, children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: AppRadius.mdAll),
          child: const Icon(Icons.groups_rounded, color: AppColors.textOnPrimary, size: 20),
        ),
        if (showName) ...[
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Zylu', style: AppTypography.sectionTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('Employee management', style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ],
      ]);
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.section});

  final ShellSection section;

  @override
  Widget build(BuildContext context) {
    final scope = AppShellScope.maybeOf(context);
    return Container(
      width: AppSpacing.sidebarWidth,
      decoration: const BoxDecoration(color: AppColors.surface, border: Border(right: BorderSide(color: AppColors.border))),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(padding: EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.xs, 0, AppSpacing.xl), child: _Brand()),
        // The navigation scrolls on very short windows instead of overflowing.
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('MENU', style: AppTypography.overline),
              const SizedBox(height: AppSpacing.sm),
              for (final d in _menuDestinations) _NavItem(destination: d, selected: d.section == section),
              const SizedBox(height: AppSpacing.lg),
              Text('HELP & ACCOUNT', style: AppTypography.overline),
              const SizedBox(height: AppSpacing.sm),
              for (final d in _helpDestinations) _NavItem(destination: d, selected: d.section == section),
            ]),
          ),
        ),
        if (scope?.userName != null) _UserTile(name: scope!.userName!, email: scope.userEmail, onSignOut: scope.onSignOut),
      ]),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.section});

  final ShellSection section;

  @override
  Widget build(BuildContext context) {
    final scope = AppShellScope.maybeOf(context);
    return Container(
      width: AppSpacing.railWidth,
      decoration: const BoxDecoration(color: AppColors.surface, border: Border(right: BorderSide(color: AppColors.border))),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg, horizontal: AppSpacing.sm),
      child: Column(children: [
        const _Brand(showName: false),
        const SizedBox(height: AppSpacing.xl),
        Expanded(
          child: SingleChildScrollView(
            child: Column(children: [
              for (final d in [..._menuDestinations, ..._helpDestinations]) _NavItem(destination: d, selected: d.section == section, rail: true),
            ]),
          ),
        ),
        if (scope?.userName != null) ...[
          Tooltip(message: '${scope!.userName}', child: AppAvatar(name: scope.userName!, seed: scope.userName!.length, size: 36)),
          const SizedBox(height: AppSpacing.sm),
          IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout_rounded), onPressed: scope.onSignOut),
        ],
      ]),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({required this.destination, required this.selected, this.rail = false});

  final _Destination destination;
  final bool selected;
  final bool rail;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.destination;
    final selected = widget.selected;
    final fg = selected ? AppColors.primary : AppColors.textSecondary;
    final bg = selected ? AppColors.primarySoft : (_hovered ? AppColors.surfaceHover : Colors.transparent);
    final icon = Icon(selected ? d.selectedIcon : d.icon, size: 22, color: fg);

    return Semantics(
      button: true,
      selected: selected,
      label: d.label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.go(d.route),
          onHover: (v) => setState(() => _hovered = v),
          borderRadius: AppRadius.mdAll,
          hoverColor: Colors.transparent,
          child: AnimatedContainer(
            duration: AppAnimations.of(context, AppAnimations.fast),
            padding: widget.rail ? const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2) : const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
            decoration: BoxDecoration(color: bg, borderRadius: AppRadius.mdAll),
            child: widget.rail
                ? Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 2), Text(d.railLabel ?? d.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppTypography.label.copyWith(color: fg))])
                : Row(children: [icon, const SizedBox(width: AppSpacing.md), Expanded(child: Text(d.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodyStrong.copyWith(color: fg)))]),
          ),
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.name, required this.email, required this.onSignOut});

  final String name;
  final String? email;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: AppRadius.mdAll, border: Border.all(color: AppColors.border)),
        child: Row(children: [
          AppAvatar(name: name, seed: name.length, size: 36),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: AppTypography.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (email != null) Text(email!, style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout_rounded, size: 20), onPressed: onSignOut),
        ]),
      );
}

/// The compact top bar's account menu.
class _AccountMenu extends StatelessWidget {
  const _AccountMenu();

  @override
  Widget build(BuildContext context) {
    final scope = AppShellScope.maybeOf(context);
    final name = scope?.userName;
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, AppSpacing.topBarHeight - 12),
      icon: name == null ? const Icon(Icons.account_circle_outlined) : AppAvatar(name: name, seed: name.length, size: 34),
      itemBuilder: (context) => [
        if (name != null) PopupMenuItem<String>(enabled: false, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: AppTypography.bodyStrong), if (scope?.userEmail != null) Text(scope!.userEmail!, style: AppTypography.caption)])),
        if (name != null) const PopupMenuDivider(),
        const PopupMenuItem<String>(value: 'profile', child: Row(children: [Icon(Icons.person_outline_rounded, size: 20), SizedBox(width: AppSpacing.md), Flexible(child: Text('Profile', overflow: TextOverflow.ellipsis))])),
        const PopupMenuItem<String>(value: 'api-docs', child: Row(children: [Icon(Icons.menu_book_outlined, size: 20), SizedBox(width: AppSpacing.md), Flexible(child: Text('API documentation', overflow: TextOverflow.ellipsis))])),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(value: 'logout', child: Row(children: [Icon(Icons.logout_rounded, size: 20), SizedBox(width: AppSpacing.md), Flexible(child: Text('Sign out', overflow: TextOverflow.ellipsis))])),
      ],
      onSelected: (value) {
        switch (value) {
          case 'logout':
            scope?.onSignOut?.call();
          case 'profile':
            context.go(Routes.profile);
          case 'api-docs':
            context.go(Routes.apiDocs);
        }
      },
    );
  }
}
