import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../providers/activity_providers.dart';
import '../providers/navigation_providers.dart';
import '../widgets/auth_guard.dart';
import 'activities_screen.dart';
import 'home_tab_screen.dart';
import 'list_screen.dart';
import 'packages_tab_screen.dart';
import 'report_tab_screen.dart';

/// Rangka app: bar navigasi bawah ikut peranan. Setiap tab ada [Navigator]
/// sendiri supaya skrol, carian dan timbunan skrin kekal bila tukar tab.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, this.initialTab});

  /// Tab awal (cth. dari pautan lama /map). Jatuh ke tab pertama jika tab
  /// itu tiada untuk peranan semasa.
  final AppTab? initialTab;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final _navKeys = {
    for (final t in AppTab.values) t: GlobalKey<NavigatorState>(),
  };
  final _scrollCtrls = {
    for (final t in AppTab.values) t: ScrollController(),
  };
  final _visited = <AppTab>{};

  /// Pilihan pengguna; null = ikut tab pertama peranan (editor/admin mula
  /// di Sumbangan, anon/pending di Penerima).
  AppTab? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialTab;
  }

  @override
  void dispose() {
    for (final c in _scrollCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Tab sah: pilihan jika masih kelihatan, jika tidak tab pertama.
  AppTab _current(List<AppTab> tabs) =>
      (_selected != null && tabs.contains(_selected)) ? _selected! : tabs.first;

  void _select(AppTab tab, List<AppTab> tabs) {
    final active = _current(tabs);
    if (tab == active) {
      // Ketik tab aktif: kembali ke akar tab dan skrol ke atas.
      _navKeys[tab]!.currentState?.popUntil((r) => r.isFirst);
      final c = _scrollCtrls[tab]!;
      if (c.hasClients) {
        c.animateTo(0,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      return;
    }
    setState(() => _selected = tab);
  }

  Widget _root(AppTab tab) {
    switch (tab) {
      case AppTab.sumbangan:
        return const AuthGuard(child: HomeTabScreen());
      case AppTab.penerima:
        return const ListScreen();
      case AppTab.pakej:
        return const AuthGuard(adminOnly: true, child: PackagesTabScreen());
      case AppTab.aktiviti:
        return const AuthGuard(adminOnly: true, child: ActivitiesScreen());
      case AppTab.laporan:
        return const ReportTabScreen();
    }
  }

  Route<dynamic> _onGenerateRoute(AppTab tab, RouteSettings settings) {
    if (settings.name == AppRoutes.list) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => PrimaryScrollController(
          controller: _scrollCtrls[tab]!,
          child: _root(tab),
        ),
      );
    }
    return AppRouter.onGenerateRoute(settings);
  }

  Future<void> _onBack(List<AppTab> tabs) async {
    final tab = _current(tabs);
    final nav = _navKeys[tab]!.currentState;
    if (nav != null && await nav.maybePop()) return;
    if (tab != tabs.first) {
      setState(() => _selected = tabs.first);
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = ref.watch(visibleTabsProvider);

    // Permintaan tukar tab dari skrin lain.
    ref.listen<AppTab?>(tabRequestProvider, (_, req) {
      if (req == null) return;
      ref.read(tabRequestProvider.notifier).state = null;
      if (ref.read(visibleTabsProvider).contains(req)) {
        setState(() => _selected = req);
      }
    });
    // Aktiviti semasa berubah: lupakan pilihan aktiviti.
    ref.listen(currentActivityProvider, (prev, next) {
      if (prev?.valueOrNull?.id != next.valueOrNull?.id) {
        ref.read(selectedActivityIdProvider.notifier).state = null;
      }
    });

    final tab = _current(tabs);
    _visited.add(tab);
    final index = tabs.indexOf(tab);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack(tabs);
      },
      child: Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            for (final t in tabs)
              // Tab belum dilawati tidak dibina (jimat sambungan dan bateri).
              _visited.contains(t)
                  ? Navigator(
                      key: _navKeys[t],
                      onGenerateRoute: (s) => _onGenerateRoute(t, s),
                    )
                  : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => _select(tabs[i], tabs),
          destinations: [
            for (final t in tabs)
              NavigationDestination(
                icon: Icon(_icon(t)),
                selectedIcon: Icon(_icon(t)),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }

  IconData _icon(AppTab t) {
    switch (t) {
      case AppTab.sumbangan:
        return Icons.volunteer_activism;
      case AppTab.penerima:
        return Icons.people;
      case AppTab.pakej:
        return Icons.inventory_2;
      case AppTab.aktiviti:
        return Icons.event;
      case AppTab.laporan:
        return Icons.bar_chart;
    }
  }
}
