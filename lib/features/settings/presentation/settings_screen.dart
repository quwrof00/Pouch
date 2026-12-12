import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';
import 'package:expensesapp/features/transactions/domain/notification_detection_interfaces.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    String? currentName,
  ) async {
    final controller = TextEditingController(text: currentName ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your Name'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Display name',
            hintText: 'e.g. Shourya',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await ref
          .read(transactionRepositoryProvider)
          .setUserName(controller.text);
    }
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    final transactions = ref.read(transactionsStreamProvider).value ?? [];
    if (transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No transactions to export.')),
      );
      return;
    }

    final buffer = StringBuffer()
      ..writeln(
        'id,timestamp,merchant,direction,category,total_inr,personal_share_inr,is_shared,note',
      );
    for (final tx in transactions) {
      final totalInr = (tx.totalAmountPaise / 100.0).toStringAsFixed(2);
      final personalInr = (tx.personalSharePaise / 100.0).toStringAsFixed(2);
      final safeMerchant = tx.merchant.replaceAll('"', '""');
      final safeNote = (tx.note ?? '').replaceAll('"', '""');
      buffer.writeln(
        '"${tx.id}","${tx.timestamp.toIso8601String()}","$safeMerchant","${tx.direction.name}","${tx.categoryId ?? 'uncategorized'}",$totalInr,$personalInr,${tx.isShared},"$safeNote"',
      );
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      p.join(
        dir.path,
        'expenses_export_${DateTime.now().millisecondsSinceEpoch}.csv',
      ),
    );
    await file.writeAsString(buffer.toString());

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported ${transactions.length} rows to ${file.path}')),
      );
    }
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all data?'),
        content: const Text(
          'This will permanently delete all transactions stored on this device. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.expense),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(transactionRepositoryProvider).clearAllData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All local transactions cleared.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final themePreset = ref.watch(themePresetProvider);
    final userName = ref.watch(userNameStreamProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _SectionHeader(title: 'Profile'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('Display name'),
              subtitle: Text(
                userName != null && userName.isNotEmpty ? userName : 'Not set',
              ),
              trailing: const Icon(Icons.edit_outlined, size: 20),
              onTap: () => _editName(context, ref, userName),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: 'Appearance'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Theme', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('System'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (val) {
                        ref
                            .read(themeModeProvider.notifier)
                            .setThemeMode(val.first);
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Color theme', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  for (final row in [
                    [AppThemePreset.obsidianIndigo, AppThemePreset.nordicCobalt],
                    [AppThemePreset.midnightTeal, AppThemePreset.warmCharcoal],
                  ]) ...[
                    Row(
                      children: [
                        for (int i = 0; i < row.length; i++) ...[
                          Expanded(
                            child: ChoiceChip(
                              label: SizedBox(
                                width: double.infinity,
                                child: Text(row[i].label),
                              ),
                              avatar: CircleAvatar(
                                backgroundColor:
                                    ThemePalette.forPreset(row[i]).primary,
                                radius: 7,
                              ),
                              selected: themePreset == row[i],
                              onSelected: (_) {
                                ref
                                    .read(themePresetProvider.notifier)
                                    .setPreset(row[i]);
                              },
                            ),
                          ),
                          if (i == 0) const SizedBox(width: AppSpacing.sm),
                        ],
                      ],
                    ),
                    if (row.first == AppThemePreset.obsidianIndigo)
                      const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: 'Transaction detection'),
          Card(
            child: Column(
              children: [
                Consumer(
                  builder: (context, ref, _) {
                    final statusAsync =
                        ref.watch(notificationAccessStatusProvider);
                    final statusText = statusAsync.when(
                      data: (s) {
                        switch (s) {
                          case NotificationAccessStatus.granted:
                            return 'Granted • Listening for Google Pay';
                          case NotificationAccessStatus.denied:
                            return 'Not granted • Tap to enable in Android Settings';
                          case NotificationAccessStatus.unavailable:
                            return 'Unavailable on this platform';
                          case NotificationAccessStatus.notConfigured:
                            return 'Not configured';
                        }
                      },
                      loading: () => 'Checking...',
                      error: (_, _) => 'Unable to check status',
                    );
                    return ListTile(
                      leading: Icon(
                        statusAsync.value == NotificationAccessStatus.granted
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_paused_outlined,
                      ),
                      title: const Text('Notification access'),
                      subtitle: Text(statusText),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await ref
                            .read(notificationAccessServiceProvider)
                            .openSystemSettings();
                        ref.invalidate(notificationAccessStatusProvider);
                      },
                    );
                  },
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.apps_rounded),
                  title: Text('Supported payment apps'),
                  subtitle: Text('Google Pay & Bank SMS (active)'),
                ),
                const Divider(height: 1),
                Consumer(
                  builder: (context, ref, _) {
                    final reminder = ref.watch(dailyReminderProvider);
                    return ListTile(
                      leading: const Icon(Icons.alarm_rounded),
                      title: const Text('Daily check-in reminder'),
                      subtitle: Text(
                        reminder.enabled
                            ? 'Every day at ${reminder.time.format(context)}'
                            : 'Disabled',
                      ),
                      trailing: Switch(
                        value: reminder.enabled,
                        onChanged: (val) => ref
                            .read(dailyReminderProvider.notifier)
                            .update(enabled: val),
                      ),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: reminder.time,
                        );
                        if (picked != null) {
                          await ref
                              .read(dailyReminderProvider.notifier)
                              .update(enabled: true, time: picked);
                        }
                      },
                    );
                  },
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.battery_saver_outlined),
                  title: Text('Background reliability'),
                  subtitle: Text(
                    'Set App info → Battery usage to "Allow background activity" / "Don\'t optimize"',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: 'Data management'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.download_rounded),
                  title: const Text('Export to CSV'),
                  subtitle: const Text('Save local transactions as CSV'),
                  onTap: () => _exportCsv(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded),
                  title: const Text('Replay onboarding'),
                  subtitle: const Text('Preview the welcome & setup flow'),
                  onTap: () => context.go('/onboarding'),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.upload_file_rounded),
                  title: Text('Import statement'),
                  subtitle: Text('Coming soon'),
                  enabled: false,
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.backup_outlined),
                  title: Text('Local backup & restore'),
                  subtitle: Text('Coming soon'),
                  enabled: false,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: AppColors.expense,
                  ),
                  title: const Text(
                    'Clear all data',
                    style: TextStyle(color: AppColors.expense),
                  ),
                  onTap: () => _confirmClearAll(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: 'Privacy'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '100% On-Device Privacy',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'All financial records are stored exclusively in a local SQLite database on your device. There is no cloud sync, no account, and no telemetry.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'When notification monitoring is enabled in a future update, the app will only read payment notifications from supported UPI apps to extract the amount, merchant, and timestamp locally.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: AppSpacing.sm),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}
