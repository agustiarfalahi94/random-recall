import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:random_recall/l10n/app_localizations.dart';

import '../../core/notifications/notification_service.dart';
import '../../core/notifications/reminder_health.dart';
import '../../core/utils/battery_optimization.dart';

/// One screen that answers "why don't my reminders arrive on this phone?".
///
/// It shows the three OS switches that can silently stop a reminder, the
/// OEM-specific steps to unlock background delivery, and a button that fires a
/// reminder immediately so the user can verify the fix without waiting.
///
/// Every row re-reads its state on resume, because the user leaves the app to
/// change these settings and comes straight back.
class ReminderHealthScreen extends StatefulWidget {
  const ReminderHealthScreen({super.key});

  @override
  State<ReminderHealthScreen> createState() => _ReminderHealthScreenState();
}

class _ReminderHealthScreenState extends State<ReminderHealthScreen>
    with WidgetsBindingObserver {
  ReminderHealth _health = const ReminderHealth.optimistic();
  OemFamily _oem = OemFamily.stock;
  bool _isLoading = true;
  bool _isSendingTest = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Settings are changed outside the app, so re-probe every time we return.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final oem = await ReminderHealthService.oemFamily();
    final health = await ReminderHealthService.check();
    if (!mounted) return;
    setState(() {
      _oem = oem;
      _health = health;
      _isLoading = false;
    });
  }

  Future<void> _openAutostartSettings() async {
    final l10n = AppLocalizations.of(context)!;
    final components = _autostartComponents(_oem);
    for (final component in components) {
      try {
        await AndroidIntent(
          action: 'android.intent.action.MAIN',
          package: component.$1,
          componentName: component.$2,
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        ).launch();
        return;
      } catch (_) {
        // Try the next candidate, then the generic page below.
      }
    }
    try {
      await AppSettings.openAppSettings();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.reminderHealthOpenSettingsFailed),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Activity candidates per OEM, in the order they are most likely to exist.
  /// Vendors rename these between OS versions, so the caller falls through to
  /// the plain app-info page when every one of them fails.
  List<(String, String)> _autostartComponents(OemFamily oem) {
    switch (oem) {
      case OemFamily.hyperos:
        return [
          (
            'com.miui.securitycenter',
            'com.miui.permcenter.autostart.AutoStartManagementActivity',
          ),
        ];
      case OemFamily.colorOs:
        return [
          (
            'com.coloros.safecenter',
            'com.coloros.safecenter.permission.startup.StartupAppListActivity',
          ),
          (
            'com.oplus.safecenter',
            'com.oplus.safecenter.startupapp.StartupAppListActivity',
          ),
          (
            'com.oneplus.security',
            'com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity',
          ),
        ];
      case OemFamily.funtouch:
        return [
          (
            'com.vivo.permissionmanager',
            'com.vivo.permissionmanager.activity.BgStartUpManagerActivity',
          ),
          (
            'com.iqoo.secure',
            'com.iqoo.secure.ui.phoneoptimize.BgStartUpManager',
          ),
        ];
      case OemFamily.stock:
        return const [];
    }
  }

  Future<void> _openNotificationSettings() async {
    try {
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
    } catch (_) {
      _showOpenSettingsFailed();
    }
  }

  Future<void> _openAlarmSettings() async {
    try {
      await AppSettings.openAppSettings(type: AppSettingsType.alarm);
    } catch (_) {
      _showOpenSettingsFailed();
    }
  }

  /// The Fix buttons exist for a user whose reminders are already failing, so a
  /// swallow here is the one thing they must not get: the row stays red with no
  /// explanation and nothing to try. Same message as the autostart fallback.
  void _showOpenSettingsFailed() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)!.reminderHealthOpenSettingsFailed,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _requestBatteryExemption() async {
    await requestIgnoreBatteryOptimizations();
  }

  Future<void> _sendTestReminder() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isSendingTest = true);
    try {
      await NotificationService.instance.sendTestNotification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.reminderHealthTestSent),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.reminderHealthTestFailed('$e')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSendingTest = false);
    }
  }

  String _oemName(AppLocalizations l10n) {
    switch (_oem) {
      case OemFamily.hyperos:
        return l10n.oemHyperosName;
      case OemFamily.colorOs:
        return l10n.oemColorOsName;
      case OemFamily.funtouch:
        return l10n.oemFuntouchName;
      case OemFamily.stock:
        return l10n.oemStockName;
    }
  }

  ({String intro, List<String> steps}) _oemInstructions(AppLocalizations l10n) {
    switch (_oem) {
      case OemFamily.hyperos:
        return (
          intro: l10n.oemHyperosIntro,
          steps: [
            l10n.oemHyperosStep1,
            l10n.oemHyperosStep2,
            l10n.oemHyperosStep3,
          ],
        );
      case OemFamily.colorOs:
        return (
          intro: l10n.oemColorOsIntro,
          steps: [
            l10n.oemColorOsStep1,
            l10n.oemColorOsStep2,
            l10n.oemColorOsStep3,
          ],
        );
      case OemFamily.funtouch:
        return (
          intro: l10n.oemFuntouchIntro,
          steps: [
            l10n.oemFuntouchStep1,
            l10n.oemFuntouchStep2,
            l10n.oemFuntouchStep3,
          ],
        );
      case OemFamily.stock:
        return (
          intro: l10n.oemStockIntro,
          steps: [l10n.oemStockStep1, l10n.oemStockStep2],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final instructions = _oemInstructions(l10n);
    final issues = _health.issues.length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reminderHealthTitle)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text(
                l10n.reminderHealthIntro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // Overall verdict
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isLoading
                      ? colorScheme.surfaceContainerHighest
                      : _health.isHealthy
                      ? colorScheme.primaryContainer
                      : colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    if (_isLoading)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    else
                      Icon(
                        _health.isHealthy
                            ? Icons.check_circle_rounded
                            : Icons.warning_amber_rounded,
                        color: _health.isHealthy
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onErrorContainer,
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isLoading
                            ? l10n.reminderHealthChecking
                            : _health.isHealthy
                            ? l10n.reminderHealthAllGood
                            : l10n.reminderHealthIssues(issues),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _health.isHealthy
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              _HealthCheckTile(
                icon: Icons.notifications_active_outlined,
                label: l10n.reminderHealthNotificationsLabel,
                ok: _health.notificationsEnabled,
                okLabel: l10n.reminderHealthNotificationsOk,
                problemLabel: l10n.reminderHealthNotificationsBlocked,
                fixLabel: l10n.reminderHealthFixBtn,
                onFix: _openNotificationSettings,
              ),
              _HealthCheckTile(
                icon: Icons.alarm_on_outlined,
                label: l10n.reminderHealthExactLabel,
                ok: _health.exactAlarmsAllowed,
                okLabel: l10n.reminderHealthExactOk,
                problemLabel: l10n.reminderHealthExactBlocked,
                fixLabel: l10n.reminderHealthFixBtn,
                onFix: _openAlarmSettings,
              ),
              _HealthCheckTile(
                icon: Icons.battery_saver_outlined,
                label: l10n.reminderHealthBatteryLabel,
                ok: _health.batteryUnrestricted,
                okLabel: l10n.reminderHealthBatteryOk,
                problemLabel: l10n.reminderHealthBatteryBlocked,
                fixLabel: l10n.reminderHealthFixBtn,
                onFix: _requestBatteryExemption,
              ),

              const SizedBox(height: 24),

              // OEM-specific guidance
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.reminderHealthStepsTitle(_oemName(l10n)),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      instructions.intro,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < instructions.steps.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              instructions.steps[i],
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_oem != OemFamily.stock) ...[
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _openAutostartSettings,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(l10n.reminderHealthOpenAutostartBtn),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 46),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _requestBatteryExemption,
                      icon: const Icon(
                        Icons.battery_charging_full_rounded,
                        size: 18,
                      ),
                      label: Text(l10n.reminderHealthOpenBatteryBtn),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 46),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Proof: fire one now
              FilledButton.icon(
                onPressed: _isSendingTest ? null : _sendTestReminder,
                icon: _isSendingTest
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(l10n.reminderHealthTestBtn),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.reminderHealthTestHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthCheckTile extends StatelessWidget {
  const _HealthCheckTile({
    required this.icon,
    required this.label,
    required this.ok,
    required this.okLabel,
    required this.problemLabel,
    required this.fixLabel,
    required this.onFix,
  });

  final IconData icon;
  final String label;
  final bool ok;
  final String okLabel;
  final String problemLabel;
  final String fixLabel;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: ok
              ? colorScheme.surfaceContainerLow
              : colorScheme.errorContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: ok
                ? colorScheme.outlineVariant.withValues(alpha: 0.4)
                : colorScheme.error.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: ok ? colorScheme.primary : colorScheme.error,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ok ? okLabel : problemLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ok
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.error,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (!ok) TextButton(onPressed: onFix, child: Text(fixLabel)),
          ],
        ),
      ),
    );
  }
}
