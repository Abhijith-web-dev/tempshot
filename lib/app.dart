import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/motion_kit.dart';
import 'features/categories/presentation/category_split_screen.dart';
import 'features/dashboard/presentation/home_screen.dart';
import 'features/dashboard/providers/screenshot_list_provider.dart';
import 'features/search/presentation/ocr_search_screen.dart';
import 'features/settings/presentation/ttl_rules_screen.dart';
import 'features/swipe_cleaner/presentation/tinder_swipe_screen.dart';

class TempshotApp extends ConsumerWidget {
  const TempshotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'tempshot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const _MainShell(),
    );
  }
}

class _MainShell extends ConsumerStatefulWidget {
  const _MainShell();

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  static const _screens = [
    HomeScreen(key: ValueKey('tab_home')),
    TinderSwipeScreen(key: ValueKey('tab_swipe')),
    CategorySplitScreen(key: ValueKey('tab_split')),
    OcrSearchScreen(key: ValueKey('tab_search')),
    TtlRulesScreen(key: ValueKey('tab_rules')),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(scanControllerProvider.notifier).runInitialScanIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(activeTabIndexProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      extendBody: true,
      body: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          if (reduceMotion) return child;
          return RepaintBoundary(
            child: FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.02, 0.0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
          );
        },
        child: _screens[index],
      ),
      bottomNavigationBar: RepaintBoundary(
        child: _FloatingPillNavBar(
          selectedIndex: index,
          onSelected: (i) => ref.read(activeTabIndexProvider.notifier).state = i,
        ),
      ),
    );
  }
}

class _FloatingPillNavBar extends StatelessWidget {
  const _FloatingPillNavBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = [
    (icon: LucideIcons.home, label: 'Home'),
    (icon: LucideIcons.flame, label: 'Swipe'),
    (icon: LucideIcons.layoutGrid, label: 'Split'),
    (icon: LucideIcons.search, label: 'Search'),
    (icon: LucideIcons.slidersHorizontal, label: 'Rules'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark ? const Color(0xFF23272B) : AppTheme.obsidian;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(38),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 70 : 42),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _FloatingNavItem(
                    icon: _items[i].icon,
                    label: _items[i].label,
                    selected: i == selectedIndex,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      pressedScale: 0.92,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppTheme.obsidian : Colors.white70,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: -0.2,
                  color: selected ? AppTheme.obsidian : Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
