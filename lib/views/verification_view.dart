import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../controllers/verification_controller.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/alarm.dart';
import '../models/exercise.dart';
import '../models/session_record.dart';
import '../widgets/exercise_art.dart';
import '../widgets/completion_dialog.dart';
import '../widgets/emergency_dismissal_dialog.dart';

class VerificationView extends StatefulWidget {
  const VerificationView({
    super.key,
    required this.app,
    required this.exercise,
    this.target = 5,
    this.alarm,
    this.verificationController,
  });

  final AlarmController app;
  final Exercise exercise;
  final int target;
  final Alarm? alarm;
  final VerificationController? verificationController;

  @override
  State<VerificationView> createState() => _VerificationViewState();
}

class _VerificationViewState extends State<VerificationView>
    with WidgetsBindingObserver {
  late final VerificationController controller;
  bool _finishing = false;
  bool _saved = false;
  bool _started = false;
  bool _completionRequested = false;
  late final String _practiceSessionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _practiceSessionId = DateTime.now().microsecondsSinceEpoch.toString();
    controller =
        widget.verificationController ??
        VerificationController(widget.exercise, widget.target);
    controller.addListener(_changed);
  }

  void _changed() {
    if (controller.complete &&
        !_completionRequested &&
        !_finishing &&
        !_saved) {
      _completionRequested = true;
      unawaited(_finish(false));
    }
  }

  Future<void> _finish(bool emergency) async {
    if (_finishing || _saved) return;
    setState(() => _finishing = true);
    // Camera cleanup must not block saving or showing the result.
    unawaited(_releaseVerification());
    try {
      if (widget.alarm != null) {
        await widget.app
            .finish(widget.alarm!, controller.count, emergency)
            .timeout(const Duration(seconds: 8));
      } else {
        await widget.app
            .practice(
              SessionRecord(
                id: _practiceSessionId,
                exercise: widget.exercise,
                count: controller.count,
                target: widget.target,
                at: DateTime.now(),
                outcome: SessionOutcome.practice,
              ),
            )
            .timeout(const Duration(seconds: 8));
      }
      if (!mounted) return;
      setState(() => _saved = true);
      if (emergency) {
        Navigator.pop(context);
      } else {
        // Show once, only after persistence succeeds. Cleanup runs separately.
        await showDialog<bool>(
          context: context,
          builder: (_) => CompletionDialog(
            count: controller.count,
            target: widget.target,
            practice: widget.alarm == null,
          ),
        );
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _releaseVerification() async {
    try {
      await Future.wait([
        controller.pause().timeout(const Duration(seconds: 4)),
        widget.app.platform
            .verificationDisplay(false)
            .timeout(const Duration(seconds: 4)),
      ]);
    } catch (error) {
      // Completion remains usable even if the device camera fails to close.
      debugPrint('RiseRep verification cleanup failed: $error');
    }
  }

  Future<void> _pinAlarm() async {
    try {
      final status = await widget.app.platform.pinActiveAlarm();
      if (!mounted) return;
      final message = switch (status) {
        'pinned' ||
        'managed' => 'RiseRep is pinned until the alarm is dismissed.',
        'requested' =>
          'Confirm Android’s screen-pinning prompt to stay in RiseRep.',
        'unlockRequired' => 'Unlock your phone before pinning RiseRep.',
        'waiting' => 'Return to the alarm screen and try again.',
        'inactive' => 'There is no active alarm to pin.',
        _ => 'Screen pinning is unavailable. Check your phone’s app-pinning settings.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _emergency() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => const EmergencyDismissalDialog(),
    );
    if (yes == true) await _finish(true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_pauseVerification());
    } else if (state == AppLifecycleState.resumed && _started && !_saved) {
      unawaited(_startVerification());
    }
  }

  Future<void> _startVerification() async {
    try {
      await controller.start();
      await widget.app.platform.verificationDisplay(controller.running);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _pauseVerification() async {
    try {
      await _releaseVerification();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_changed);
    controller.dispose();
    unawaited(widget.app.platform.verificationDisplay(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.alarm == null || _saved,
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.alarm == null || _saved,
        title: Text(
          widget.alarm == null ? 'Practice movement' : 'Time to rise',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  widget.exercise.label,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(widget.exercise.placement),
                const SizedBox(height: 20),
                if (controller.camera.camera?.value.isInitialized == true &&
                    controller.running)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: SizedBox(
                      height: 300,
                      child: ColoredBox(
                        color: Colors.black,
                        child: Center(
                          child: CameraPreview(controller.camera.camera!),
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Center(
                      child: ExerciseArt(exercise: widget.exercise, size: 170),
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  '${controller.count} / ${widget.target}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (controller.count / widget.target).clamp(0, 1),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 12),
                Text(
                  controller.error ??
                      (_started
                          ? controller.counter.feedback
                          : 'Position your phone before starting'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                if (widget.alarm != null && !_saved) ...[
                  const Text(
                    'Pin RiseRep to stay on this alarm screen. Android may ask for confirmation. Your phone’s unpin gesture remains available.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _finishing ? null : _pinAlarm,
                    icon: const Icon(Icons.push_pin_outlined),
                    label: const Text('Pin alarm screen'),
                  ),
                  const SizedBox(height: 16),
                ],
                if (!widget.app.platform.supported)
                  const Text(
                    'Camera verification requires the Android app. This platform supports interface preview only.',
                  ),
                if (!_saved &&
                    !_finishing &&
                    (!controller.running || controller.error != null))
                  FilledButton.icon(
                    onPressed:
                        !widget.app.platform.supported || controller.starting
                        ? null
                        : () {
                            _started = true;
                            _startVerification();
                          },
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      controller.starting
                          ? 'Opening camera…'
                          : _started
                          ? 'Retry camera'
                          : 'Start verification',
                    ),
                  ),
                if (controller.complete && !_saved && !_finishing)
                  FilledButton(
                    onPressed: () => _finish(false),
                    child: const Text('Retry saving completion'),
                  ),
                if (_finishing && !_saved)
                  const Center(child: CircularProgressIndicator()),
                const SizedBox(height: 12),
                const Text(
                  'Frames stay on your device. No video is recorded.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (widget.alarm != null)
                  TextButton(
                    onPressed: _finishing ? null : _emergency,
                    child: const Text('Emergency help'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
