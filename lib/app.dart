import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'core/services/background_worker_service.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/motion_kit.dart';
import 'core/widgets/terms_consent_dialog.dart';
import 'features/categories/presentation/category_split_screen.dart';
import 'features/dashboard/presentation/home_screen.dart';
import 'features/dashboard/providers/screenshot_list_provider.dart';
import 'features/search/presentation/ocr_search_screen.dart';
import 'features/settings/presentation/app_update_screen.dart';
import 'features/settings/presentation/ttl_rules_screen.dart';
import 'features/settings/presentation/widgets/update_banner_card.dart';
import 'features/settings/providers/app_update_provider.dart';
import 'features/swipe_cleaner/presentation/tinder_swipe_screen.dart';
import 'features/swipe_cleaner/presentation/trash_review_screen.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class TempshotApp extends ConsumerWidget {
  const TempshotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      navigatorKey: appNavigatorKey,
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

class _MainShellState extends ConsumerState<_MainShell>
    with WidgetsBindingObserver {
  static const _screens = [
    HomeScreen(key: ValueKey('tab_home')),
    TinderSwipeScreen(key: ValueKey('tab_swipe')),
    TrashReviewScreen(key: ValueKey('tab_queue'), isEmbeddedTab: true),
    CategorySplitScreen(key: ValueKey('tab_split')),
    OcrSearchScreen(key: ValueKey('tab_search')),
    TtlRulesScreen(key: ValueKey('tab_rules')),
  ];

  bool _isUpdateDialogShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.onNotificationTap = (payload) {
      if (payload == NotificationService.payloadAppUpdate && mounted) {
        ref.read(appUpdateProvider.notifier).runAutoCheckIfEnabled(force: true);
        appNavigatorKey.currentState?.push(
          MaterialPageRoute<void>(builder: (_) => const AppUpdateScreen()),
        );
      }
    };
    Future.microtask(() async {
      final scanCtrl = ref.read(scanControllerProvider.notifier);
      final accepted = await scanCtrl.hasAcceptedTerms();
      if (accepted) {
        scanCtrl.runInitialScanIfNeeded();
      } else if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          final ok = await showTermsConsentDialog(context, ref);
          if (ok && mounted) {
            await ref
                .read(scanControllerProvider.notifier)
                .runInitialScanIfNeeded();
          }
        });
      }
      final updateCtrl = ref.read(appUpdateProvider.notifier);
      updateCtrl.runAutoCheckIfEnabled();
      final isTestBinding = WidgetsBinding.instance.runtimeType
          .toString()
          .contains('Test');
      if (!isTestBinding) {
        updateCtrl.startForegroundPeriodicChecks();
        NotificationService.instance.requestPermissions();
      }
      final pendingPayload = NotificationService.consumePendingLaunchPayload();
      if (pendingPayload == NotificationService.payloadAppUpdate && mounted) {
        appNavigatorKey.currentState?.push(
          MaterialPageRoute<void>(builder: (_) => const AppUpdateScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      ref.read(appUpdateProvider.notifier).runAutoCheckIfEnabled();
    } else if (state == AppLifecycleState.paused) {
      if (ref.read(scanControllerProvider.notifier).isScanning) {
        BackgroundWorkerService.enqueueImmediateScan();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppUpdateState>(appUpdateProvider, (prev, next) {
      if (next.showPopupModal &&
          !(prev?.showPopupModal ?? false) &&
          !_isUpdateDialogShowing &&
          mounted) {
        _isUpdateDialogShowing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            _isUpdateDialogShowing = false;
            return;
          }
          showSystemUpdateModal(context, ref).whenComplete(() {
            _isUpdateDialogShowing = false;
          });
        });
      }
    });
    final index = ref.watch(activeTabIndexProvider);
    final queueCount =
        ref.watch(trashQueueSummariesProvider).valueOrNull?.length ?? 0;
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
          queueCount: queueCount,
          onSelected: (i) => ref.read(activeTabIndexProvider.notifier).state = i,
        ),
      ),
    );
  }
}

class _FloatingPillNavBar extends StatelessWidget {
  const _FloatingPillNavBar({
    required this.selectedIndex,
    required this.queueCount,
    required this.onSelected,
  });

  final int selectedIndex;
  final int queueCount;
  final ValueChanged<int> onSelected;

  static const _items = [
    (icon: LucideIcons.home, label: 'Home'),
    (icon: LucideIcons.flame, label: 'Swipe'),
    (icon: LucideIcons.trash2, label: 'Queue'),
    (icon: LucideIcons.layoutGrid, label: 'Split'),
    (icon: LucideIcons.search, label: 'Search'),
    (icon: LucideIcons.slidersHorizontal, label: 'Rules'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark ? AppTheme.elevatedTeal : AppTheme.deepTeal;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final alignX = -1.0 + (2.0 * selectedIndex / (_items.length - 1));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: RepaintBoundary(
          child: Container(
            height: 68,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(36),
              border: Border.all(
                color: isDark ? AppTheme.borderTeal : Colors.transparent,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.voidTeal.withAlpha(isDark ? 90 : 48),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Design Spell gliding active pill indicator
                AnimatedAlign(
                  alignment: Alignment(alignX, 0),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / _items.length,
                    heightFactor: 1.0,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: AppTheme.lavender,
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < _items.length; i++)
                      Expanded(
                        child: _FloatingNavItem(
                          icon: _items[i].icon,
                          label: _items[i].label,
                          selected: i == selectedIndex,
                          badgeCount: i == 2 ? queueCount : 0,
                          onTap: () {
                            if (i != selectedIndex) {
                              MotionHaptics.selection();
                            }
                            onSelected(i);
                          },
                        ),
                      ),
                  ],
                ),
              ],
            ),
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
    this.badgeCount = 0,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? AppTheme.deepTeal
        : AppTheme.warmBone.withValues(alpha: 0.72);
    return SpringTap(
      pressedScale: 0.92,
      enableHaptics: false,
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(icon, size: 18, color: fg),
                    if (badgeCount > 0)
                      Positioned(
                        right: -7,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.deepTeal
                                : Theme.of(context).colorScheme.error,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeCount > 99 ? '99+' : '$badgeCount',
                            style: TextStyle(
                              color: selected
                                  ? AppTheme.warmBone
                                  : Colors.white,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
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
                    color: fg,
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
