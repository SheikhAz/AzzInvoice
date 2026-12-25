// components/Shell.jsx: top bar, top tabs from 960 up, bottom tab bar below.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'ui.dart';

enum ShellTab {
  home('/', 'Home', AppIcons.home),
  invoices('/invoices', 'Invoices', AppIcons.file),
  customers('/customers', 'Customers', AppIcons.users),
  products('/products', 'Products', AppIcons.box),
  settings('/settings', 'Settings', AppIcons.gear);

  const ShellTab(this.path, this.label, this.icon);
  final String path, label;
  final AppIcons icon;

  bool matches(String location) => switch (this) {
    ShellTab.home => location == '/',
    ShellTab.invoices => location.startsWith('/invoices') || location.startsWith('/invoice/'),
    _ => location.startsWith(path),
  };
}

typedef ShellBusiness = ({String id, String name});

class Shell extends StatelessWidget {
  const Shell({
    super.key,
    required this.path,
    required this.businesses,
    required this.activeBusinessId,
    required this.onNavigate,
    required this.onSwitchBusiness,
    required this.onAddBusiness,
    required this.child,
    this.online = true,
    this.syncText = 'Saved on this device',
    this.onSync,
  });

  final String path;
  final List<ShellBusiness> businesses;
  final String activeBusinessId;
  final ValueChanged<String> onNavigate, onSwitchBusiness;
  final VoidCallback onAddBusiness;
  final bool online;
  final String syncText;
  final VoidCallback? onSync;

  /// Usually a [PageScroll].
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final desktop = MediaQuery.sizeOf(context).width >= Breakpoints.nav;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(c),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopBar(shell: this, desktop: desktop),
              Expanded(child: child),
            ],
          ),
        ),
        bottomNavigationBar: desktop ? null : _TabBar(path: path, onNavigate: onNavigate),
      ),
    );
  }
}

/// Horizontal padding of `.wrap` for a given available width.
double wrapInset(double width) => math.max(0, (width - Breakpoints.wrap) / 2) + (width >= Breakpoints.nav ? Space.lg : Space.md);

/// Width of the page column. It changes only on resize, unlike sliver
/// constraints, which change on every scroll frame.
class PageWidth extends InheritedWidget {
  const PageWidth({super.key, required this.width, required super.child});
  final double width;

  static double? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PageWidth>()?.width;

  @override
  bool updateShouldNotify(PageWidth old) => old.width != width;
}

/// The page body: centres slivers in the 1120 column with the `.main` spacing.
class PageScroll extends StatelessWidget {
  const PageScroll({super.key, required this.slivers, this.controller});
  final List<Widget> slivers;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final side = wrapInset(box.maxWidth);
        final bottom = box.maxWidth >= Breakpoints.nav ? Space.x2l : Space.xl;
        return PageWidth(
          width: box.maxWidth - 2 * side,
          child: CustomScrollView(
            controller: controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, Space.lg, side, bottom),
                sliver: SliverMainAxisGroup(slivers: slivers),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.shell, required this.desktop});
  final Shell shell;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(bottom: BorderSide(color: c.rule)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Padding(
          padding: EdgeInsets.symmetric(horizontal: wrapInset(box.maxWidth)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              spacing: Space.sm,
              children: [
                // The status keeps its natural width; the business name gives way first.
                Expanded(
                  child: Row(
                    spacing: Space.sm,
                    children: [
                      Flexible(child: _BusinessSwitcher(shell: shell)),
                      if (desktop)
                        Padding(
                          padding: const EdgeInsets.only(left: Space.xs),
                          child: Semantics(
                            container: true,
                            label: 'Main',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: Space.x2s,
                              children: [
                                for (final t in ShellTab.values)
                                  _TopTab(tab: t, active: t.matches(shell.path), onTap: () => shell.onNavigate(t.path)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: Space.xs,
                      children: [
                        AppIcon(shell.online ? AppIcons.cloud : AppIcons.cloudoff, size: 18, color: c.muted),
                        Flexible(
                          child: GestureDetector(
                            onTap: shell.onSync,
                            child: Text(
                              shell.online ? shell.syncText : 'Offline, saving on this device',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(c.muted, size: FontSizes.sm),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BusinessSwitcher extends StatelessWidget {
  const _BusinessSwitcher({required this.shell});
  final Shell shell;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = shell.businesses.where((b) => b.id == shell.activeBusinessId).map((b) => b.name).firstOrNull ?? '';
    final maxName = MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 288.0 : 160.0;
    return AnchoredDropdown(
      anchor: (context, toggle, _) => Pressable(
        onPressed: toggle,
        builder: (context, hovered, pressed) => Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: Space.xs),
          decoration: BoxDecoration(
            color: pressed ? c.paper2 : (hovered ? c.paper3 : Colors.transparent),
            borderRadius: BorderRadius.circular(Radii.input),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.x2s,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxName),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(c.ink, weight: FontWeight.w600),
                  ),
                ),
              ),
              AppIcon(AppIcons.chevron, size: 16, color: c.ink),
            ],
          ),
        ),
      ),
      itemsBuilder: (context, close) => [
        for (final b in shell.businesses)
          MenuRow(
            label: b.name,
            icon: b.id == shell.activeBusinessId ? AppIcons.check : null,
            selected: b.id == shell.activeBusinessId,
            onPressed: () {
              close();
              shell.onSwitchBusiness(b.id);
            },
          ),
        Container(
          margin: const EdgeInsets.only(top: Space.x2s),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.colors.rule)),
          ),
          child: MenuRow(
            label: 'Add another business',
            icon: AppIcons.plus,
            onPressed: () {
              close();
              shell.onAddBusiness();
            },
          ),
        ),
      ],
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({required this.tab, required this.active, required this.onTap});
  final ShellTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onPressed: onTap,
      selected: active,
      builder: (context, hovered, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
        decoration: BoxDecoration(
          color: pressed ? c.paper2 : (hovered || active ? c.paper3 : Colors.transparent),
          borderRadius: BorderRadius.circular(Radii.input),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(tab.label, style: AppText.body(hovered || active ? c.ink : c.muted, weight: FontWeight.w500)),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.path, required this.onNavigate});
  final String path;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.cotton,
        border: Border(top: BorderSide(color: c.rule2)),
      ),
      child: SafeArea(
        top: false,
        child: Semantics(
          container: true,
          label: 'Main',
          child: Row(
            children: [
              for (final t in ShellTab.values)
                Expanded(
                  child: Pressable(
                    onPressed: () => onNavigate(t.path),
                    selected: t.matches(path),
                    builder: (context, _, pressed) {
                      final color = t.matches(path) ? c.accent2 : c.muted;
                      return Container(
                        constraints: const BoxConstraints(minHeight: 60),
                        color: pressed ? c.paper2 : Colors.transparent,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: Space.x3s,
                          children: [
                            const SizedBox(height: Space.x2s),
                            AppIcon(t.icon, size: 22, color: color),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(t.label, style: AppText.body(color, size: FontSizes.sm)),
                            ),
                            const SizedBox(height: Space.x2s),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
