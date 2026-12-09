import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/alarm.dart';
import '../services/onboarding_store.dart';
import '../widgets/alarm_card.dart';
import '../widgets/section_heading.dart';
import 'alarm_editor_view.dart';
import 'exercises_view.dart';
import 'history_view.dart';
import 'first_run_setup_dialog.dart';
import 'onboarding_view.dart';
import 'settings_view.dart';
import 'verification_view.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.controller, this.onboardingStore});

  final AlarmController controller;
  final OnboardingStore? onboardingStore;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with WidgetsBindingObserver {
  int _tab = 0;
  bool _startupReady = false;
  late final OnboardingStore _onboarding;
  bool _showingAlarm = false;
  bool _checkingFirstRunSetup = false;
  bool _showingFirstRunSetup = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _onboarding = widget.onboardingStore ?? OnboardingStore();
    _startupReady = !widget.controller.platform.supported;
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_checkActive);
    widget.controller.addListener(_checkFirstRunSetup);
    unawaited(widget.controller.refresh());
    _poll = Timer.periodic(
      const Duration(seconds: 3),
      (_) => widget.controller.refresh(),
    );
  }

  void _checkActive() {
    final alarm = widget.controller.activeAlarm;
    if (alarm == null) {
      _checkFirstRunSetup();
    }
    if (alarm == null || _showingAlarm || !mounted) return;
    _showingAlarm = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => VerificationView(
            app: widget.controller,
            exercise: alarm.exercise,
            target: alarm.target,
            alarm: alarm,
          ),
        ),
      );
      _showingAlarm = false;
      await widget.controller.refresh();
      _checkFirstRunSetup();
    });
  }

  void _checkFirstRunSetup() {
    if (!mounted ||
        !widget.controller.platform.supported ||
        widget.controller.loading ||
        widget.controller.activeAlarm != null ||
        _checkingFirstRunSetup ||
        _showingFirstRunSetup) {
      return;
    }
    _checkingFirstRunSetup = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final onboarding = _onboarding;
        if (!await onboarding.completed()) {
          if (!mounted || widget.controller.activeAlarm != null) return;
          _showingFirstRunSetup = true;
          final completed = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const OnboardingView()),
          );
          if (completed != true) return;
          await onboarding.complete();
        }
        if (!mounted || widget.controller.activeAlarm != null) return;
        if (await onboarding.setupCompleted() ||
            !mounted ||
            widget.controller.activeAlarm != null) {
          return;
        }
        _showingFirstRunSetup = true;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => FirstRunSetupDialog(controller: widget.controller),
        );
        await onboarding.completeSetup();
      } catch (error) {
        if (mounted) showError(context, error);
      } finally {
        _showingFirstRunSetup = false;
        _checkingFirstRunSetup = false;
        if (mounted && widget.controller.activeAlarm == null) {
          setState(() => _startupReady = true);
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refresh();
      _poll ??= Timer.periodic(
        const Duration(seconds: 3),
        (_) => widget.controller.refresh(),
      );
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
      _poll = null;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_checkActive);
    widget.controller.removeListener(_checkFirstRunSetup);
    super.dispose();
  }

  void _edit([Alarm? alarm]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          AlarmEditorView(controller: widget.controller, alarm: alarm),
    ),
  );

  void _settings() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => SettingsView(controller: widget.controller),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => !_startupReady || widget.controller.loading
        ? Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/branding/startup_logo.jpg',
                      width: 200,
                      height: 200,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 24),
                    const CircularProgressIndicator(
                      semanticsLabel: 'Loading RiseRep',
                    ),
                  ],
                ),
              ),
            ),
          )
        : Scaffold(
            appBar: AppBar(
              title: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.wb_twilight_rounded, color: AppColors.green),
                  SizedBox(width: 10),
                  Text(
                    'RiseRep',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.8,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  onPressed: _settings,
                  tooltip: 'Alarm readiness',
                  icon: const Icon(Icons.tune_rounded),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: widget.controller.loading
                      ? const Center(child: CircularProgressIndicator())
                      : switch (_tab) {
                          0 => _alarms(context),
                          1 => ExercisesView(controller: widget.controller),
                          _ => HistoryView(controller: widget.controller),
                        },
                ),
              ),
            ),
            floatingActionButton: _tab == 0
                ? FloatingActionButton.extended(
                    onPressed: () => _edit(),
                    backgroundColor: AppColors.ink,
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.add),
                    label: const Text('New alarm'),
                  )
                : null,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.alarm_outlined),
                  selectedIcon: Icon(Icons.alarm),
                  label: 'Alarms',
                ),
                NavigationDestination(
                  icon: Icon(Icons.accessibility_new_outlined),
                  selectedIcon: Icon(Icons.accessibility_new),
                  label: 'Move',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history),
                  label: 'History',
                ),
              ],
            ),
          ),
  );

  Widget _alarms(BuildContext context) {
    final c = widget.controller;
    final next = c.nextAlarm;
    return RefreshIndicator(
      onRefresh: c.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 110),
        children: [
          Text(
            'Make room for\nyour morning.',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 12),
          const Text('A little movement. A fresh beginning.'),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.wb_sunny_outlined,
                      color: AppColors.mint,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'UP NEXT',
                      style: TextStyle(
                        color: AppColors.mint,
                        letterSpacing: 2,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  next == null
                      ? 'Your next chapter\nstarts here.'
                      : alarmTime(context, next.hour, next.minute),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: next == null ? 28 : 48,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  next == null
                      ? 'Set an alarm and choose your movement.'
                      : '${shortDate(next.nextAt)} · ${next.exercise.label} · ${next.target} reps',
                  style: const TextStyle(color: AppColors.mint),
                ),
              ],
            ),
          ),
          if (!c.platform.supported || !c.permissions.ready)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.info_outline, color: AppColors.green),
                title: Text(
                  c.platform.supported
                      ? 'Finish your alarm setup'
                      : 'Interface preview',
                ),
                subtitle: Text(
                  c.platform.supported
                      ? 'Allow exact alarms and notifications before enabling alarms.'
                      : 'Scheduled alarms and camera verification require Android.',
                ),
                trailing: c.platform.supported
                    ? TextButton(
                        onPressed: _settings,
                        child: const Text('Set up'),
                      )
                    : null,
              ),
            ),
          if (c.error != null)
            Text(c.error!, style: const TextStyle(color: Colors.red)),
          SectionHeading(
            'Your alarms',
            trailing: Text('${c.alarms.length} saved'),
          ),
          if (c.alarms.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  const Icon(
                    Icons.alarm_add_rounded,
                    size: 40,
                    color: AppColors.green,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'A morning of your own',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tap New alarm to create your first routine.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ...c.alarms.map(
              (a) => AlarmCard(
                alarm: a,
                onTap: () => _edit(a),
                onToggle: (value) async {
                  try {
                    await c.toggle(a, value);
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
