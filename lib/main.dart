import 'dart:ui';

import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:random_recall/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/notifications/background_worker.dart';
import 'core/notifications/notification_service.dart';
import 'core/notifications/reminder_telemetry.dart';
import 'core/services/analytics_service.dart';
import 'core/services/root_detection_service.dart';
import 'core/utils/battery_optimization.dart';
import 'providers/app_provider.dart';
import 'screens/home/home_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'core/sync/sync_service.dart';
import 'screens/auth/login_screen.dart';
import 'core/auth/auth_service.dart';
import 'core/streak/streak_service.dart';
import 'core/ads/ad_service.dart';
import 'core/tutorial/tour_service.dart';
import 'widgets/ad_banner_widget.dart';
import 'screens/question/notification_question_screen.dart';
import 'screens/question/permission_required_screen.dart';
import 'screens/auth/verify_email_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Initialize device ID in SharedPreferences if not already present.
/// Device ID will be read by sync and analytics services on subsequent calls.
Future<void> _getOrCreateDeviceId() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString('device_id');

    if (deviceId == null) {
      // First run: generate and store
      try {
        deviceId = const Uuid().v4();
      } catch (e) {
        // Fallback if UUID generation fails (rare)
        deviceId = DateTime.now().millisecondsSinceEpoch.toString();
        debugPrint(
          'Main: UUID generation failed, using timestamp fallback: $deviceId',
        );
      }
      await prefs.setString('device_id', deviceId);
      debugPrint('Main: Generated new device ID: $deviceId');
    } else {
      debugPrint('Main: Using stored device ID: $deviceId');
    }
  } catch (e) {
    // Critical fallback: if SharedPreferences fails entirely
    debugPrint('Main: SharedPreferences error: $e');
  }
}

/// Runs all pre-runApp initialization. Extracted so integration tests can
/// call it directly without going through runApp().
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _getOrCreateDeviceId();
  await Firebase.initializeApp();
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
  );

  // Crashlytics: route Flutter and async errors to Crashlytics
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
    !kDebugMode,
  );
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // Performance Monitoring: disable collection in debug builds
  await FirebasePerformance.instance.setPerformanceCollectionEnabled(
    !kDebugMode,
  );

  // Reminder telemetry: resolve the OEM family once and stamp it on reminder
  // events. Reminders are the retention loop, and OEM battery managers are the
  // usual reason they stop arriving — a drop is meaningless unattributed.
  AnalyticsService.instance.setOemFamily(await detectOemFamily()).ignore();

  // Remote Config: set defaults that mirror current hardcoded values,
  // then fetch latest in the background (applied next cold start)
  final rc = FirebaseRemoteConfig.instance;
  await rc.setConfigSettings(
    RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: const Duration(hours: 1),
    ),
  );
  await rc.setDefaults(const {
    'notif_frequency_free': 3,
    'notif_start_hour': 8,
    'notif_end_hour': 20,
  });
  rc.fetchAndActivate().ignore(); // non-blocking; defaults used this session

  // Initialize StreakService local cache (SharedPreferences only — no Firestore).
  // Firestore sync happens in initializeUserSession() after auth is confirmed.
  await StreakService.instance.initialize();

  // Initialize the interactive tour's local flag cache.
  await TourService.instance.initialize();

  // Wire up navigator key so notification taps can navigate
  NotificationService.instance.navigatorKey = navigatorKey;

  // Initialize the AdMob SDK in the background — it performs a network call and
  // must NOT block the first frame on cold start. Every user sees ads: the app
  // is a single full version with no subscription tier.
  AdService.instance.initialize().ignore();

  runApp(const RandomRecallApp());

  // Handle cold-start from notification tap (navigator not ready during init)
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final startupTrace = FirebasePerformance.instance.newTrace(
      'cold_start_post_frame',
    );
    await startupTrace.start();
    // Root/jailbreak detection — informational only. Runs post-frame so it
    // never delays the first frame. The one-time warning dialog renders in
    // HomeScreen after auth.
    await RootDetectionService.instance.detect();
    RootDetectionService.instance.trackStatus().ignore();
    try {
      // Initialize service and check launch details
      await NotificationService.instance.init();

      // Proactively prompt for permission on startup if missing
      if (!await NotificationService.instance.hasPermission()) {
        await NotificationService.instance.requestPermission();
      }

      // Clear any mirror-log entries for questions deleted since last run
      // so the badge doesn't stay stuck after deletions.
      await NotificationService.instance.cleanStaleMirrorEntries();

      // Report reminders that fired while the app was closed, before the
      // launch-tap handler marks its own entry as accounted for.
      await NotificationService.instance.logDeliveredReminders();

      await NotificationService.instance.handleNotificationLaunch();

      final prefs = await SharedPreferences.getInstance();
      final onboardingComplete = prefs.getBool('onboarding_complete') ?? false;

      // Reload user on startup safely
      final currentUser = AuthService.instance.currentUser;
      if (currentUser != null) {
        try {
          await currentUser.reload();
        } on FirebaseAuthException catch (e) {
          // Only end the session on definitive account-level failures (user
          // deleted/disabled, credentials revoked). Transient failures (no
          // network yet at cold start, timeouts) must NOT sign the user out —
          // HyperOS aggressively kills the app in the background, so every
          // reopen is a cold start and a momentary network hiccup would
          // otherwise log the user out on every launch.
          if (e.code == 'user-not-found' ||
              e.code == 'user-disabled' ||
              e.code == 'invalid-user-token' ||
              e.code == 'user-token-expired') {
            debugPrint(
              'main.dart: User reload failed (${e.code}). Signing out...',
            );
            await AuthService.instance.signOut();
          } else {
            debugPrint(
              'main.dart: User reload failed (${e.code}) — keeping session.',
            );
          }
        } catch (e) {
          // Non-Firebase errors (SocketException, TimeoutException, ...) are
          // almost always transient — keep the persisted session.
          debugPrint('main.dart: User reload failed ($e) — keeping session.');
        }
      }

      final user = AuthService.instance.currentUser;

      final isVerified = AuthService.isVerifiedUser(user);
      if (onboardingComplete && isVerified) {
        SyncService.instance.performRestore().ignore();
        await registerNotificationWorker().catchError(
          (e) => debugPrint('WorkManager failed: $e'),
        );
      }

      // Track app open once the frame is fully live
      AnalyticsService.instance.trackAppOpen().ignore();
    } catch (e) {
      debugPrint('Startup background tasks failed: $e');
    } finally {
      await startupTrace.stop();
    }

    // For existing users who updated the app: silently request battery
    // optimisation whitelist if not already granted. The system dialog only
    // appears once and is non-blocking — no UX disruption.
    final prefs = await SharedPreferences.getInstance();
    final onboardingComplete = prefs.getBool('onboarding_complete') ?? false;
    if (onboardingComplete) {
      isIgnoringBatteryOptimizations().then((isIgnoring) {
        if (!isIgnoring) requestIgnoreBatteryOptimizations();
      });
    }
  });
}

class RandomRecallApp extends StatefulWidget {
  const RandomRecallApp({super.key});

  @override
  State<RandomRecallApp> createState() => _RandomRecallAppState();
}

class _RandomRecallAppState extends State<RandomRecallApp>
    with WidgetsBindingObserver {
  bool _hasPermission = true;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check permission when user returns from system settings
    if (state == AppLifecycleState.resumed) {
      _checkPermission();
    }
  }

  Future<void> _checkPermission() async {
    final has = await NotificationService.instance.hasPermission();
    if (mounted) {
      setState(() {
        _hasPermission = has;
        _isChecking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppProvider())],
      child: Builder(
        builder: (ctx) {
          final locale = ctx.select<AppProvider, Locale?>((p) => p.locale);
          return MaterialApp(
            title: 'Random Recall',
            debugShowCheckedModeBanner: false,
            navigatorKey: navigatorKey,
            navigatorObservers: const [],
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _buildTheme(Brightness.light),
            darkTheme: _buildTheme(Brightness.dark),
            themeMode: ThemeMode.system,
            // When ads are off (kAdsEnabled == false) the wrapper is skipped
            // entirely, so no ad Stack/MediaQuery override sits above the app.
            builder: (context, child) =>
                kAdsEnabled ? _AdBannerWrapper(child: child!) : child!,
            home: _isChecking
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
                : !_hasPermission
                ? const PermissionRequiredScreen()
                : StreamBuilder<User?>(
                    stream: AuthService.instance.authStateChanges,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Scaffold(
                          body: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final user = snapshot.data;
                      if (user == null) return const LoginScreen();

                      // ROBUST GATE: Check if user is Google or Anonymous
                      final isGoogle = user.providerData.any(
                        (p) => p.providerId == 'google.com',
                      );
                      final isAnonymous = user.isAnonymous;

                      // Phone users are verified by OTP — include them.
                      final bool isVerified =
                          isGoogle ||
                          isAnonymous ||
                          user.emailVerified ||
                          user.phoneNumber != null;

                      if (!isVerified) {
                        return const VerifyEmailScreen();
                      }

                      return const _HomeGate();
                    },
                  ),
            // Named routes for notification tap navigation
            onGenerateRoute: (settings) {
              if (settings.name == '/question') {
                final questionId = settings.arguments as int?;
                return MaterialPageRoute(
                  builder: (_) =>
                      NotificationQuestionScreen(questionId: questionId),
                );
              }
              if (settings.name == '/question_practice') {
                final questionId = settings.arguments as int?;
                return MaterialPageRoute(
                  builder: (_) => NotificationQuestionScreen(
                    questionId: questionId,
                    isPractice: true,
                  ),
                );
              }
              return null;
            },
          );
        },
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: Colors.deepPurple,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

class _HomeGate extends StatefulWidget {
  const _HomeGate();

  @override
  State<_HomeGate> createState() => _HomeGateState();
}

class _HomeGateState extends State<_HomeGate> {
  bool _isChecking = true;
  bool _onboardingComplete = false;

  @override
  void initState() {
    super.initState();
    _initFlow();
  }

  Future<void> _initFlow() async {
    final prefs = await SharedPreferences.getInstance();
    bool complete = prefs.getBool('onboarding_complete') ?? false;
    bool justRestored = false;

    debugPrint('HomeGate: _initFlow start — onboarding_complete=$complete');

    // CRITICAL GUARD: If onboarding_complete is false but the user is
    // logged in and verified, check Firestore DIRECTLY for existing data.
    // This bypasses all sync timing issues — we ask the source of truth.
    if (!complete) {
      final user = AuthService.instance.currentUser;
      debugPrint(
        'HomeGate: user=${user?.uid}, emailVerified=${user?.emailVerified}',
      );
      final isVerified = user != null && AuthService.isVerifiedUser(user);
      if (isVerified) {
        debugPrint('HomeGate: Checking cloud for existing user data...');
        try {
          final userDoc = FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid);
          final qSnap = await userDoc.collection('questions').limit(1).get();
          final sSnap = await userDoc
              .collection('score_records')
              .limit(1)
              .get();
          final hasCloudData = qSnap.docs.isNotEmpty || sSnap.docs.isNotEmpty;
          debugPrint('HomeGate: Cloud data check — hasCloudData=$hasCloudData');

          if (hasCloudData) {
            // Existing user — restore their data from cloud
            await SyncService.instance.performRestore(
              force: true,
              isInitialLogin: true,
            );
            complete = prefs.getBool('onboarding_complete') ?? false;
            debugPrint(
              'HomeGate: After restore — onboarding_complete=$complete',
            );

            // Failsafe: if performRestore didn't set the flag (e.g. due
            // to a silent error), set it ourselves. The user has cloud
            // data, so they are NOT a new user.
            if (!complete) {
              debugPrint(
                'HomeGate: performRestore did not set onboarding_complete, '
                'setting manually (user has cloud data)',
              );
              await prefs.setBool('onboarding_complete', true);
              complete = true;
            }
            justRestored = true;
          }
        } catch (e) {
          debugPrint('HomeGate: Cloud data check failed: $e');
        }
      }
    }

    if (!complete) {
      debugPrint('HomeGate: Showing onboarding (no cloud data found)');
    } else if (justRestored) {
      // Just logged in and restored — skip device check.
      // The restore already claimed this device in Firestore.
      debugPrint('HomeGate: Just restored, skipping _checkActiveDevice');
    } else {
      // Returning user on the same device — check if another device took over.
      debugPrint('HomeGate: Checking active device...');
      await _checkActiveDevice();
    }

    if (mounted) {
      setState(() {
        _onboardingComplete = complete;
        _isChecking = false;
      });
    }
    debugPrint(
      'HomeGate: _initFlow done — showing=${complete ? "home" : "onboarding"}',
    );
  }

  /// Check if this device is still the active device.
  /// If another device has logged in, silently log out.
  Future<void> _checkActiveDevice() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final localDeviceId = prefs.getString('device_id');

      if (localDeviceId == null) {
        // Device ID wasn't generated yet (shouldn't happen, but be safe)
        return;
      }

      final userDocRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);
      final userDoc = await userDocRef
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));

      if (!userDoc.exists) return;

      final remoteDeviceId = userDoc['last_active_device_id'] as String?;
      debugPrint(
        'HomeGate: Device check — local=$localDeviceId, remote=$remoteDeviceId',
      );

      if (remoteDeviceId != null && remoteDeviceId != localDeviceId) {
        // The cloud claim is stale: a previous installation wrote it, or an
        // earlier claim write failed (e.g. before the Firestore rules were
        // deployed). A mismatch alone is NOT proof that another device is
        // active, so silently signing out here logs the user out on every
        // cold start after any reinstall — instead, re-claim this device
        // (this device is in use right now).
        debugPrint('HomeGate: Mismatch — re-claiming device $localDeviceId');
        try {
          await userDocRef.set({
            'last_active_device_id': localDeviceId,
          }, SetOptions(merge: true));
        } catch (e) {
          // Never sign out because a claim write failed.
          debugPrint('HomeGate: Re-claim failed (staying logged in): $e');
        }
      }
    } catch (e) {
      debugPrint('HomeGate: Error checking active device: $e');
      // Don't fail the init flow if the check errors
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return _onboardingComplete ? const HomeScreen() : const OnboardingScreen();
  }
}

// ── Persistent ad banner wrapper ─────────────────────────────────────────────

/// Wraps the entire app to place a persistent ad banner at the bottom of every
/// screen. The banner:
///   • is hidden while the keyboard is up (an `AdWidget` is a platform view and
///     mounting one during text entry introduced typing lag)
///   • is hidden while the user is on a question-answering screen
///   • sits ABOVE the system gesture zone / navigation bar
///   • stays behind the keyboard (keyboard overlays it — same behaviour as
///     Baby Tracker by NIGHP SOFTWARE)
class _AdBannerWrapper extends StatefulWidget {
  const _AdBannerWrapper({required this.child});
  final Widget child;

  @override
  State<_AdBannerWrapper> createState() => _AdBannerWrapperState();
}

class _AdBannerWrapperState extends State<_AdBannerWrapper> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The banner can only be requested from somewhere that is always mounted:
    // AdBannerWidget itself is only built when an ad is already loaded. This
    // also re-requests on rotation (MediaQuery change), which is why the width
    // is passed down rather than captured once.
    AdService.instance.ensureBannerLoaded(MediaQuery.sizeOf(context).width);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final keyboardVisible = mq.viewInsets.bottom > 0;

    return ValueListenableBuilder<bool>(
      valueListenable: AdService.instance.bannerVisible,
      builder: (context, bannerVisible, _) {
        // When keyboard is up the keyboard already covers the banner, so we
        // don't add extra bottom padding (avoids double-compressing content).
        final bannerHeight = AdService.instance.bannerHeight;
        final bottomPad = (bannerVisible && !keyboardVisible)
            ? bannerHeight
            : 0.0;

        return Stack(
          children: [
            // Propagate extra bottom padding so Scaffolds leave room for banner
            MediaQuery(
              data: mq.copyWith(
                padding: mq.padding.copyWith(
                  bottom: mq.padding.bottom + bottomPad,
                ),
              ),
              child: widget.child,
            ),

            // Banner: positioned above the system gesture/nav zone. Hidden
            // entirely while the keyboard is up — keeping an `AdWidget`
            // (platform view) mounted during text entry is what made typing
            // laggy in v0.13.20.
            if (bannerVisible && !keyboardVisible)
              Positioned(
                left: 0,
                right: 0,
                bottom: mq.viewPadding.bottom,
                child: const AdBannerWidget(),
              ),
          ],
        );
      },
    );
  }
}
