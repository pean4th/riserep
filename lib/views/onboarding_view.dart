import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/onboarding_controller.dart';
import '../core/app_theme.dart';
import '../models/exercise.dart';
import '../models/onboarding_step.dart';
import '../widgets/exercise_art.dart';

class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key, this.canClose = false});
  final bool canClose;
  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  final _controller = OnboardingController();
  final _pages = PageController();
  void _move(int delta) => _pages.animateToPage(
    _controller.index + delta,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );
  @override
  void dispose() {
    _pages.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.canClose,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.wb_twilight_rounded,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'RiseRep',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (widget.canClose)
                          IconButton(
                            onPressed: () => Navigator.pop(context, false),
                            tooltip: 'Close guide',
                            icon: const Icon(Icons.close),
                          ),
                        Text(
                          '${_controller.index + 1} / ${_controller.length}',
                          semanticsLabel:
                              'Step ${_controller.index + 1} of ${_controller.length}',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: _controller.length,
                      onPageChanged: _controller.select,
                      itemBuilder: (context, index) =>
                          _step(OnboardingStep.steps[index]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < _controller.length; i++)
                              Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                width: i == _controller.index ? 24 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: i == _controller.index
                                      ? AppColors.green
                                      : AppColors.line,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            if (_controller.index > 0) ...[
                              TextButton(
                                onPressed: () => _move(-1),
                                child: const Text('Back'),
                              ),
                              const SizedBox(width: 16),
                            ],
                            Expanded(
                              child: FilledButton(
                                onPressed: _controller.isLast
                                    ? () => Navigator.pop(context, true)
                                    : () => _move(1),
                                child: Text(
                                  _controller.isLast ? 'Get started' : 'Next',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Widget _step(OnboardingStep step) => LayoutBuilder(
    builder: (context, constraints) {
      final artSize = math.min(
        (constraints.maxHeight * .35).clamp(100.0, 200.0),
        (constraints.maxWidth - 60) / 1.3,
      );
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 12),
            SizedBox(
              height: artSize,
              child: Center(child: _art(step.art, artSize)),
            ),
            const SizedBox(height: 28),
            Text(
              step.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            Text(
              step.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      );
    },
  );
  Widget _art(OnboardingArt art, double size) => switch (art) {
    OnboardingArt.welcome => ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Image.asset(
        'assets/branding/startup_logo.jpg',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    ),
    OnboardingArt.exercises => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ExerciseArt(exercise: Exercise.pushUps, size: size * .65),
        const SizedBox(width: 12),
        ExerciseArt(exercise: Exercise.armRaises, size: size * .65),
      ],
    ),
    OnboardingArt.camera || OnboardingArt.focus => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(36),
      ),
      child: Icon(
        art == OnboardingArt.camera
            ? Icons.camera_alt_outlined
            : Icons.push_pin_outlined,
        size: size * .45,
        color: AppColors.green,
      ),
    ),
  };
}
