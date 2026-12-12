import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/core/utils/currency_formatter.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';
import 'package:expensesapp/features/transactions/domain/notification_detection_interfaces.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  final _budgetController = TextEditingController();
  late final AnimationController _bgController;

  int _currentPage = 0;
  String? _selectedProblem;
  String? _selectedRole;
  bool _showAllSet = false;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);
  }

  static const _problems = [
    'Forgetting to log small expenses',
    'Splitting bills with friends',
    'Not knowing my daily limit',
    'Overspending before month-end',
  ];

  static const _roles = [
    'Student',
    'Working Professional',
    'Freelancer / Self-Employed',
    'Other',
  ];

  @override
  void dispose() {
    _bgController.dispose();
    _pageController.dispose();
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    final repo = ref.read(transactionRepositoryProvider);
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      await repo.setUserName(name);
    }
    final paise = CurrencyFormatter.parseRupeesToPaise(_budgetController.text);
    if (paise != null && paise > 0) {
      await repo.setMonthlyBudgetPaise(paise);
    }
    await repo.setOnboardingCompleted(true);
    if (!mounted) return;
    setState(() => _showAllSet = true);
    await Future.delayed(const Duration(milliseconds: 1800));
    if (mounted) {
      context.go('/home');
    }
  }

  void _nextPage() {
    if (_currentPage < 3) {
      FocusScope.of(context).unfocus();
      _pageController.nextPage(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = context.appColors.primary;
    final name = _nameController.text.trim();

    return Scaffold(
      body: AnimatedBuilder(
        animation: _bgController,
        builder: (context, child) {
          final t = _bgController.value;
          final base = theme.scaffoldBackgroundColor;
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1.0 + t * 0.6, -1.0),
                end: Alignment(1.0, 1.0 - t * 0.6),
                colors: [
                  Color.lerp(base, primary, 0.24)!,
                  base,
                  Color.lerp(base, AppColors.income, 0.16)!,
                ],
              ),
            ),
            child: child,
          );
        },
        child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(
            scale: 0.92 + (0.08 * value),
            child: child,
          ),
        ),
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: _showAllSet
              ? Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) => Opacity(
                      opacity: value,
                      child: Transform.scale(
                        scale: 0.92 + (0.08 * value),
                        child: child,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 64,
                          color: primary,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          name.isNotEmpty
                              ? 'You\'re all set, $name!'
                              : 'You\'re all set!',
                          style: theme.textTheme.displayMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Your Pouch is ready.',
                          style: theme.textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: List.generate(4, (index) {
                      final active = index == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? primary
                              : theme.colorScheme.onSurface.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  TextButton(
                    onPressed: _finishOnboarding,
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (idx) => setState(() => _currentPage = idx),
                  children: [
                    _NameStep(
                      controller: _nameController,
                      accent: primary,
                      onChanged: () => setState(() {}),
                    ),
                    _ChoiceStep(
                      icon: Icons.track_changes_rounded,
                      title: name.isNotEmpty
                          ? 'Hi, $name!'
                          : 'Welcome!',
                      subtitle:
                          'What\'s your main challenge with tracking your budget?',
                      options: _problems,
                      selected: _selectedProblem,
                      accent: primary,
                      onSelect: (val) => setState(() => _selectedProblem = val),
                    ),
                    _ChoiceStep(
                      icon: Icons.person_outline_rounded,
                      title: 'About you',
                      subtitle: 'Which best describes you right now?',
                      options: _roles,
                      selected: _selectedRole,
                      accent: primary,
                      onSelect: (val) => setState(() => _selectedRole = val),
                    ),
                    _BudgetAndAccessStep(
                      controller: _budgetController,
                      accent: primary,
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _nextPage,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(_currentPage == 3 ? 'Get Started' : 'Continue'),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
      ),
    );
  }
}

class _NameStep extends StatelessWidget {
  final TextEditingController controller;
  final Color accent;
  final VoidCallback onChanged;

  const _NameStep({
    required this.controller,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - value)),
          child: child,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.lg),
                  Text.rich(
                    TextSpan(
                      style: theme.textTheme.displayLarge,
                      children: [
                        const TextSpan(text: 'Welcome to '),
                        TextSpan(
                          text: 'Pouch!',
                          style: TextStyle(color: accent),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  for (final line in const [
                    'Every UPI tap adds up faster than you think.',
                    'Pouch catches your payments as they happen.',
                    'Splits bills cleanly.',
                    'Tells you what is left for today, all on your phone.',
                  ]) ...[
                    Text(
                      line,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  const Spacer(),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'What would you like to be called?',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: controller,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => onChanged(),
                    decoration: const InputDecoration(
                      labelText: 'Your name',
                      hintText: 'e.g. Shourya',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceStep extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> options;
  final String? selected;
  final Color accent;
  final ValueChanged<String> onSelect;

  const _ChoiceStep({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.accent,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: Icon(icon, size: 32, color: accent),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(title, style: theme.textTheme.displayMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(subtitle, style: theme.textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.lg),
        for (final option in options) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: InkWell(
              onTap: () => onSelect(option),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: selected == option
                      ? accent.withValues(alpha: 0.14)
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(
                    color: selected == option
                        ? accent
                        : context.appColors.border,
                    width: selected == option ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  option,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: selected == option
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _BudgetAndAccessStep extends ConsumerWidget {
  final TextEditingController controller;
  final Color accent;

  const _BudgetAndAccessStep({
    required this.controller,
    required this.accent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final statusAsync = ref.watch(notificationAccessStatusProvider);
    final isGranted = statusAsync.value == NotificationAccessStatus.granted;

    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: Icon(Icons.savings_outlined, size: 36, color: accent),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Set your monthly budget', style: theme.textTheme.displayMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Optional — helps calculate how much you can safely spend each day.',
              style: theme.textTheme.bodyLarge,
            ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Monthly budget (₹)',
            prefixText: '₹ ',
            hintText: 'e.g. 15000',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: () async {
            await ref
                .read(notificationAccessServiceProvider)
                .openSystemSettings();
            ref.invalidate(notificationAccessStatusProvider);
          },
          icon: Icon(
            isGranted ? Icons.check_circle_outline : Icons.notifications_none_rounded,
          ),
          label: Text(
            isGranted
                ? 'Notification Access Granted'
                : 'Enable Notification Access',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Consumer(
          builder: (context, ref, _) {
            final reminder = ref.watch(dailyReminderProvider);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.alarm_rounded),
              title: const Text('Daily check-in reminder'),
              subtitle: Text(
                reminder.enabled
                    ? 'Every day at ${reminder.time.format(context)}'
                    : 'Disabled',
              ),
              trailing: Switch(
                value: reminder.enabled,
                onChanged: (val) =>
                    ref.read(dailyReminderProvider.notifier).update(enabled: val),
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
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tip: Set Battery usage to "Allow background activity" / "Don\'t optimize" in App info so Android doesn\'t pause detection.',
          style: theme.textTheme.bodyMedium,
        ),
      ],
        ),
      ),
    );
  }
}
