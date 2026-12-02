import 'package:flutter/material.dart';
import '../../core/theme.dart';
import 'catalog_screen.dart';
import 'orders_screen.dart';
import 'service_screen.dart';

/// Customer / dealer home: bottom navigation between Shop, Orders and Service.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  static const _tabs = [CatalogScreen(), OrdersScreen(), ServiceScreen()];
  int _tab = 0;
  // Tabs are built on first visit so their Firestore listeners don't start
  // at launch; once built they stay alive to keep scroll and form state.
  final _visited = {0};
  // Fades the newly selected tab in.
  late final _fade = AnimationController(
    vsync: this,
    duration: Motion.medium,
    value: 1,
  );

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _tab) return;
    setState(() {
      _tab = i;
      _visited.add(i);
    });
    _fade.duration = Motion.of(context, Motion.medium);
    _fade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FadeTransition(
        opacity: CurvedAnimation(parent: _fade, curve: Motion.curve),
        child: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _visited.contains(i) ? _tabs[i] : const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _select,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        animationDuration: Motion.medium,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Shop',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.build_outlined),
            selectedIcon: Icon(Icons.build),
            label: 'Service',
          ),
        ],
      ),
    );
  }
}
