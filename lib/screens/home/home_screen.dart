import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:random_recall/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../core/ads/ad_service.dart';
import '../../core/auth/auth_service.dart';
import '../../core/database/database_helper.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/services/root_detection_service.dart';
import '../../main.dart' show navigatorKey;
import '../../core/streak/streak_service.dart';
import '../../core/sync/sync_service.dart';
import '../../core/tutorial/tour_service.dart';
import '../../widgets/tour/tour_overlay.dart';
import '../analytics/analytics_screen.dart';
import '../categories/manage_categories_screen.dart';
import '../profile/profile_screen.dart';
import '../question/notification_question_screen.dart';
import '../question/question_screen.dart';
import '../question/questions_list_screen.dart';
import '../settings/faq_screen.dart';
import '../settings/notification_schedule_screen.dart';
import '../settings/reminder_health_screen.dart';
import '../auth/display_name_setup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  // Key for the tour overlay so the Settings sheet can re-run the tour.
  final _tourKey = GlobalKey<TourOverlayState>();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    // TourOverlay must wrap the Scaffold (inside the Navigator's subtree) so
    // its Showcase widgets can spotlight the app bar / nav bar / tabs.
    return TourOverlay(
      key: _tourKey,
      // The tour's steps start on the Home tab — reset the visible tab so a
      // replay from Settings/another tab always begins at the practice button.
      onBeforeStart: () => setState(() => _currentIndex = 0),
      // The tour drives tab changes through the screen's own setState — the
      // same mechanism as a real nav tap.
      onSwitchTab: (index) => setState(() => _currentIndex = index),
      // The gear step opens the settings sheet through the screen's own
      // handler (same as a real tap) — no element-tree walking.
      onOpenSettings: () => _showSettingsSheet(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            l10n.appTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            TourTarget(
              targetKey: TourService.instance.settingsGearKey,
              child: IconButton(
                onPressed: () => _showSettingsSheet(context),
                icon: const Icon(Icons.settings_outlined),
                tooltip: l10n.settingsTooltip,
              ),
            ),
          ],
        ),
        body: IndexedStack(
          index: _currentIndex,
          children: const [
            _HomeTab(),
            QuestionsListScreen(),
            AnalyticsScreen(),
            ProfileScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) =>
              setState(() => _currentIndex = index),
          backgroundColor: colorScheme.surface,
          indicatorColor: colorScheme.primaryContainer,
          destinations: [
            NavigationDestination(
              icon: TourTarget(
                targetKey: TourService.instance.navHomeKey,
                child: const Icon(Icons.home_outlined),
              ),
              selectedIcon: const Icon(Icons.home_rounded),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: TourTarget(
                targetKey: TourService.instance.navQuestionsKey,
                child: const Icon(Icons.format_list_bulleted_outlined),
              ),
              selectedIcon: const Icon(Icons.format_list_bulleted_rounded),
              label: l10n.navQuestions,
            ),
            NavigationDestination(
              icon: TourTarget(
                targetKey: TourService.instance.navAnalyticsKey,
                child: const Icon(Icons.bar_chart_outlined),
              ),
              selectedIcon: const Icon(Icons.bar_chart_rounded),
              label: l10n.navAnalytics,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outlined),
              selectedIcon: const Icon(Icons.person_rounded),
              label: l10n.profilePageTitle,
            ),
          ],
        ),
      ),
    );
  }

  void _showSettingsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Allows the sheet to expand to fit its content
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) =>
          _SettingsSheet(onReplayTour: () => _tourKey.currentState?.start()),
    );
  }
}

// ── Settings bottom sheet ─────────────────────────────────────────────────────

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({this.onReplayTour});

  /// Called (after the sheet dismisses) when the user taps "Take a tour".
  final VoidCallback? onReplayTour;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  bool _isSendingTest = false;
  bool _isSyncingManual = false;

  Future<void> _syncNow() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isSyncingManual = true);
    try {
      await SyncService.instance.performRestore(force: true);
      if (!mounted) return;
      Navigator.of(context).pop(); // Close settings sheet on success
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.syncCompleteSnack)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.syncFailedSnack(e.toString()))),
      );
    } finally {
      if (mounted) setState(() => _isSyncingManual = false);
    }
  }

  Future<void> _sendTestNotification() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    setState(() => _isSendingTest = true);
    try {
      await NotificationService.instance.sendTestNotification();
      if (nav.canPop()) nav.pop(); // Close settings sheet
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.testNotifSentSnack),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.testNotifFailedSnack(e.toString()))),
      );
    } finally {
      if (mounted) setState(() => _isSendingTest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final user = AuthService.instance.currentUser;
    // More robust check: is the primary sign-in provider Google?
    final isGoogle =
        user?.providerData.any((p) => p.providerId == 'google.com') ?? false;

    final providerLabel = isGoogle ? l10n.providerGoogle : l10n.providerEmail;
    final providerIcon = isGoogle
        ? Icons.g_mobiledata_rounded
        : Icons.alternate_email_rounded;

    // The persistent ad banner is drawn above the whole app from main.dart, and
    // a modal sheet only strips the *top* padding from MediaQuery. Without this
    // SafeArea the sheet's content ran to the screen edge and the banner sat on
    // top of the last row (Sign out). Consuming the bottom padding here reserves
    // exactly the strip the banner occupies — the wrapper has already added the
    // banner's height to it — which is what every Scaffold page in the app does.
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize
                .min, // Still min to keep it compact on large screens
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text(
                l10n.settingsTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 24),

              // Sync Now button
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.sync_rounded, color: colorScheme.primary),
                ),
                title: Text(
                  l10n.syncDataNow,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.syncSubtitle),
                trailing: _isSyncingManual
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 20),
                onTap: _isSyncingManual ? null : _syncNow,
              ),

              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.syncSingleDeviceNote,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(),

              // Test notification button
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text('🔔', style: TextStyle(fontSize: 20)),
                  ),
                ),
                title: Text(
                  l10n.sendTestNotification,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.sendTestSubtitle),
                trailing: _isSendingTest
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right_rounded),
                onTap: _isSendingTest ? null : _sendTestNotification,
              ),

              const Divider(),

              if (TourService.enabled)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(Icons.tour_outlined, size: 20),
                    ),
                  ),
                  title: Text(
                    l10n.tourReplayTile,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(l10n.tourReplaySubtitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    final onReplay = widget.onReplayTour;
                    Navigator.of(context).pop();
                    // Let the sheet-close animation finish before spotlighting.
                    Future<void>.delayed(const Duration(milliseconds: 350), () {
                      onReplay?.call();
                    });
                  },
                ),

              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text('⏰', style: TextStyle(fontSize: 20)),
                  ),
                ),
                title: Text(
                  l10n.notifScheduleMenuItem,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.notifScheduleMenuSubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationScheduleScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              // Why reminders do not arrive on HyperOS/ColorOS/Funtouch:
              // one screen with the three OS switches, OEM steps and a test send.
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.shield_outlined,
                      color: colorScheme.onPrimaryContainer,
                      size: 22,
                    ),
                  ),
                ),
                title: Text(
                  l10n.reminderHealthMenuItem,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.reminderHealthMenuSubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ReminderHealthScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text('🏷️', style: TextStyle(fontSize: 20)),
                  ),
                ),
                title: Text(
                  l10n.manageCategoriesMenuItem,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.manageCategoriesMenuSubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ManageCategoriesScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.rate_review_rounded,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                title: Text(
                  l10n.sendFeedbackMenuItem,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.sendFeedbackMenuSubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _showFeedbackDialog(context),
              ),

              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.help_outline_rounded,
                      color: colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
                title: Text(
                  l10n.faqMenuItem,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.faqMenuSubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const FaqScreen()));
                },
              ),

              const Divider(),

              // Ad privacy entry point. Google requires a persistent way back to
              // the UMP privacy options when the user's region/message needs it,
              // so the row only appears when the SDK reports it as required.
              FutureBuilder<bool>(
                future: AdService.instance.isPrivacyOptionsRequired(),
                builder: (context, snapshot) {
                  if (snapshot.data != true) return const SizedBox.shrink();
                  return Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.privacy_tip_outlined,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        title: Text(
                          l10n.adPrivacyTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(l10n.adPrivacySubtitle),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final nav = Navigator.of(context);
                          final shown = await AdService.instance
                              .showPrivacyOptionsForm();
                          if (!shown) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(l10n.adPrivacyUnavailable),
                              ),
                            );
                          } else if (nav.canPop()) {
                            nav.pop();
                          }
                        },
                      ),
                      const Divider(),
                    ],
                  );
                },
              ),

              // Language switcher
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.language_rounded,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  l10n.language,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(l10n.languageSubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _showLanguageDialog(context),
              ),

              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.logout_rounded,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
                title: Text(
                  l10n.signOut,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Row(
                  children: [
                    Icon(
                      providerIcon,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '$providerLabel • ${user?.email ?? "User"}',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                onTap: () async {
                  final l10n = AppLocalizations.of(context)!;
                  // Use the root navigator directly — Navigator.of(context) inside a
                  // bottom sheet can resolve to the sheet's sub-tree navigator and
                  // silently fail to clear routes on the MaterialApp navigator.
                  final rootNav = navigatorKey.currentState!;
                  final messenger = ScaffoldMessenger.of(context);

                  // Show loading dialog on the root navigator so popUntil can
                  // dismiss it together with the settings sheet in one shot.
                  rootNav.push(
                    DialogRoute(
                      context: rootNav.overlay!.context,
                      barrierDismissible: false,
                      builder: (_) => Center(
                        child: Card(
                          margin: const EdgeInsets.all(32),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 16),
                                Text(
                                  l10n.signingOutSafely,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.backingUpData,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );

                  try {
                    await AuthService.instance.signOut(
                      onBeforeFinalSignOut: () async {
                        // Clear every modal route (dialog + sheet) from the root
                        // navigator so LoginScreen is immediately visible when the
                        // StreamBuilder switches after _auth.signOut() fires.
                        rootNav.popUntil((route) => route.isFirst);
                      },
                    );
                  } catch (e) {
                    if (rootNav.canPop()) rootNav.pop();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(l10n.signOutFailedSnack(e.toString())),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFeedbackDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    Navigator.of(context).pop(); // close settings sheet first
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.sendFeedbackDialogTitle),
        content: TextField(
          controller: controller,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(hintText: l10n.feedbackHint),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.send),
          ),
        ],
      ),
    );

    if (submitted == true && controller.text.trim().isNotEmpty) {
      try {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        await FirebaseFirestore.instance.collection('feedback').add({
          'uid': uid,
          'message': controller.text.trim(),
          'submitted_at': FieldValue.serverTimestamp(),
        });
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.feedbackSentSnack)));
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.feedbackFailedSnack)));
        }
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });
  }

  void _showLanguageDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final appProvider = context.read<AppProvider>();
    final currentLocale = appProvider.locale?.languageCode ?? 'en';
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.language),
        children: [
          RadioGroup<String>(
            groupValue: currentLocale,
            onChanged: (v) {
              if (v == null) return;
              appProvider.setLocale(Locale(v));
              Navigator.of(ctx).pop();
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<String>(
                  title: Text(l10n.languageEnglish),
                  value: 'en',
                ),
                RadioListTile<String>(
                  title: Text(l10n.languageIndonesian),
                  value: 'id',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Home tab with Practice Now button ────────────────────────────────────────

class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> with WidgetsBindingObserver {
  int _unansweredCount = 0;
  bool _displayNamePromptShown = false;

  // Interactive-tour coordination: the tour starts only after the first-frame
  // prompts (display name / rooted-device warning) have fully resolved.
  bool _displayNameResolved = false;
  bool _rootWarningVisible = false;
  bool _tourStartPending = false;

  StreamSubscription<void>? _answeredSub;
  StreamSubscription<void>? _databaseUpdateSub;
  Timer? _nextNotifTimer;
  Timer? _initRetryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Refresh badge immediately whenever a notification is answered anywhere
    // (covers the case where _onNotificationTapped pushes the answer screen
    // directly without going through the home screen's own navigation).
    _answeredSub = NotificationService.instance.onNotificationAnswered.listen(
      (_) => _refreshData(),
    );

    // Refresh data whenever the database is updated (e.g., after sync restore)
    _databaseUpdateSub = DatabaseHelper.instance.onDatabaseUpdated.listen(
      (_) => _refreshData(),
    );

    _refreshData();
    // The notification plugin initializes in the post-frame callback (main.dart),
    // which runs after the widget tree is built. Retry once after init is likely
    // complete so the badge picks up notifications that fired while closed.
    _initRetryTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) _refreshData();
    });

    // Check if challenge daily requirement is met
    StreakService.instance.checkChallengeDailyRequirement().catchError(
      (e) => debugPrint('HomeTab: Daily challenge check failed: $e'),
    );

    // Defer display name dialog until after the first frame is fully built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkAndShowDisplayNamePrompt(),
    );

    // One-time rooted-device warning (informational — never blocks anything).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkAndShowRootWarning(),
    );
  }

  @override
  void dispose() {
    _initRetryTimer?.cancel();
    _answeredSub?.cancel();
    _databaseUpdateSub?.cancel();
    _nextNotifTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkAndShowDisplayNamePrompt() async {
    if (_displayNamePromptShown) return;
    final user = FirebaseAuth.instance.currentUser;
    debugPrint(
      'HomeTab: Checking display name. User: ${user?.uid}, DisplayName: "${user?.displayName}"',
    );

    if (user != null &&
        (user.displayName == null || user.displayName!.isEmpty)) {
      _displayNamePromptShown = true;
      debugPrint('HomeTab: Showing display name setup dialog');
      // Show display name setup screen
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false, // Can't dismiss for new users
          builder: (context) => DisplayNameSetupScreen(
            canDismiss: false,
            onComplete: () {
              debugPrint('HomeTab: Display name setup completed');
              _displayNameResolved = true;
              // Dialog will auto-close, refresh home screen
              setState(() {});
              _scheduleTourStart();
            },
          ),
        );
      } else {
        debugPrint('HomeTab: Widget not mounted, skipping display name dialog');
      }
    } else {
      debugPrint(
        'HomeTab: User has displayName set or user is null, skipping dialog',
      );
      _displayNameResolved = true;
      _scheduleTourStart();
    }
  }

  /// Shows a one-time, dismissible warning when the device is rooted or
  /// jailbroken. Informational only — no features are blocked or hidden.
  Future<void> _checkAndShowRootWarning() async {
    if (!await RootDetectionService.instance.shouldShowWarning()) return;
    if (!mounted) return;

    await RootDetectionService.instance.markWarningShown();
    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;
    _rootWarningVisible = true;
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.security_rounded),
        title: Text(l10n.rootWarningTitle),
        content: Text(l10n.rootWarningBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.rootWarningGotIt),
          ),
        ],
      ),
    );
    _rootWarningVisible = false;
    _scheduleTourStart();
  }

  /// Schedules the interactive tour once the first-frame prompts (display name
  /// / rooted-device warning) have resolved. Runs at most once per app session.
  /// No-op while the tour is disabled.
  void _scheduleTourStart() {
    if (!TourService.enabled) {
      debugPrint('HomeTab: Tour disabled, skipping auto-start.');
      return;
    }
    if (_tourStartPending) return;
    if (!_displayNameResolved) return; // re-triggered when it resolves
    if (_rootWarningVisible) return; // re-triggered once the warning closes
    if (!TourService.instance.shouldShowTour()) {
      debugPrint('HomeTab: Tour already completed/skipped, not auto-starting.');
      return;
    }
    _tourStartPending = true;
    debugPrint('HomeTab: Scheduling tour start...');
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Let any closing dialog/sheet animation settle before spotlighting.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      debugPrint('HomeTab: Starting tour now.');
      TourOverlay.start(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshData();
      StreakService.instance.checkChallengeDailyRequirement().catchError(
        (e) => debugPrint('HomeTab: Daily challenge check failed: $e'),
      );
    }
  }

  Future<void> _refreshData() async {
    final unanswered = await NotificationService.instance.getUnansweredCount();

    if (mounted) {
      setState(() {
        _unansweredCount = unanswered;
      });
    }

    // Schedule a one-shot timer to fire exactly when the next notification is
    // due, so the badge updates in real time while the app is in the foreground.
    _nextNotifTimer?.cancel();
    _nextNotifTimer = null;
    try {
      final log = await NotificationService.instance.getMirrorLog();
      final now = DateTime.now();
      DateTime? nextTime;
      for (final entry in log) {
        final t = DateTime.tryParse(entry['time'] as String? ?? '');
        if (t != null && t.isAfter(now)) {
          if (nextTime == null || t.isBefore(nextTime)) nextTime = t;
        }
      }
      if (nextTime != null && mounted) {
        // Add 2s buffer so the OS alarm has time to fire and the mirror log
        // entry's scheduled time is safely in the past for isBefore() checks.
        _nextNotifTimer = Timer(
          nextTime.difference(now) + const Duration(seconds: 2),
          _refreshData,
        );
      }
    } catch (e) {
      debugPrint('HomeTab: badge timer setup error: $e');
    }
  }

  Future<void> _startChallengeFlow(int duration) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificationScheduleScreen(
          isStartingChallenge: true,
          challengeDuration: duration,
        ),
      ),
    );
    _refreshData();
  }

  Future<void> _stopChallengeFlow() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.challengeStopTitle),
        content: Text(l10n.challengeStopBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: Text(l10n.challengeStopAction),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await StreakService.instance.resetChallenge();
      _refreshData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName ?? 'Random Recall';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
      child: Column(
        children: [
          // ── Welcome message ──────────────────────────────────────────────
          Text(
            l10n.welcomeMessage(displayName),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),

          // ── Hero section ─────────────────────────────────────────────────
          GestureDetector(
            onTap: () async {
              if (_unansweredCount > 0) {
                final navigator = Navigator.of(context);
                final questionId = await NotificationService.instance
                    .getOldestUnansweredQuestionId();
                if (mounted) {
                  navigator
                      .push(
                        MaterialPageRoute(
                          builder: (_) => NotificationQuestionScreen(
                            questionId: questionId,
                          ),
                        ),
                      )
                      .then((_) => _refreshData());
                }
              }
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.2),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text('🧠', style: TextStyle(fontSize: 48)),
                  ),
                ),
                if (_unansweredCount > 0)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: colorScheme.error,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colorScheme.surface,
                          width: 3,
                        ),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      child: Center(
                        child: Text(
                          '$_unansweredCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.readyToRecall,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.homeSubtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          TourTarget(
            targetKey: TourService.instance.practiceButtonKey,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context)
                    .push(
                      MaterialPageRoute(
                        builder: (_) => const QuestionScreen(isPractice: true),
                      ),
                    )
                    .then((_) => _refreshData()); // refresh on return
              },
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(l10n.practiceNow),
            ),
          ),

          const SizedBox(height: 32),

          // ── Challenge mode card ──────────────────────────────────────────
          _ChallengeModeCard(
            onStartChallenge: _startChallengeFlow,
            onStopChallenge: _stopChallengeFlow,
          ),
        ],
      ),
    );
  }
}

// ── Challenge mode card ───────────────────────────────────────────────────────

class _ChallengeModeCard extends StatelessWidget {
  const _ChallengeModeCard({
    required this.onStartChallenge,
    required this.onStopChallenge,
  });

  final void Function(int duration) onStartChallenge;
  final VoidCallback onStopChallenge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final streakService = StreakService.instance;
    final isActive = streakService.isChallengeActive;
    final day = streakService.challengeDay;
    final total = streakService.challengeDuration;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive
              ? colorScheme.primary.withValues(alpha: 0.4)
              : colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🏆', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.challengeModeCardTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    l10n.challengeDayProgress(day, total),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 8),

          if (isActive) ...[
            Text(
              l10n.challengeActiveDesc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            // Progress bar
            Row(
              children: List.generate(total, (i) {
                final filled = i < day;
                return Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: i < total - 1 ? 4 : 0),
                    height: 8,
                    decoration: BoxDecoration(
                      color: filled
                          ? colorScheme.primary
                          : colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onStopChallenge,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.error,
                  side: BorderSide(
                    color: colorScheme.error.withValues(alpha: 0.5),
                  ),
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(l10n.challengeStopButton),
              ),
            ),
          ] else ...[
            Text(
              l10n.challengeInactiveDesc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onStartChallenge(7),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(l10n.challengeSevenDay),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => onStartChallenge(14),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(l10n.challengeFourteenDay),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
