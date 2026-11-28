
import 'package:flutter/material.dart';

import 'account_page.dart';
import 'dashboard_page.dart';
import 'reports_page.dart';
import 'ui_kit.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  // Lets MainShell control the selected filter in ReportsPage.
  final GlobalKey<ReportsPageState> _reportsPageKey =
  GlobalKey<ReportsPageState>();

  late final Widget _dashboardPage = DashboardPage(
    onViewAllReports: () => _openReports(),
  );

  late final ReportsPage _reportsPage = ReportsPage(
    key: _reportsPageKey,
  );

  late final List<Widget> _pages = [
    _dashboardPage,
    _reportsPage,
    const AccountPage(),
  ];

  void _select(int index) {
    if (index == _index) return;

    setState(() {
      _index = index;
    });
  }

  void _openReports([String? status]) {
    setState(() {
      _index = 1;
    });

    if (status != null) {
      _reportsPageKey.currentState?.selectStatus(status);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && mounted) {
          setState(() {
            _index = 0;
          });
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: IndexedStack(
          index: _index,
          children: _pages,
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.ivory,
            border: const Border(
              top: BorderSide(
                color: AppColors.sageBorder,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.forest.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: AppColors.ivory,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              height: 68,
              indicatorColor: AppColors.mintSoft,
              iconTheme: WidgetStateProperty.resolveWith((states) {
                final selected =
                states.contains(WidgetState.selected);

                return IconThemeData(
                  color: selected
                      ? AppColors.forest
                      : AppColors.textSecondary,
                  size: 26,
                );
              }),
              labelTextStyle:
              WidgetStateProperty.resolveWith((states) {
                final selected =
                states.contains(WidgetState.selected);

                return TextStyle(
                  fontSize: 12,
                  fontWeight: selected
                      ? FontWeight.w800
                      : FontWeight.w500,
                  color: selected
                      ? AppColors.forest
                      : AppColors.textSecondary,
                );
              }),
            ),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.assignment_outlined),
                  selectedIcon: Icon(Icons.assignment_rounded),
                  label: 'My Reports',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Account',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}