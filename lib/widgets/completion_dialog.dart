import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// A single, bounded celebration. Painting never intercepts the dialog buttons.
class CompletionDialog extends StatelessWidget {
  const CompletionDialog({
    super.key,
    required this.count,
    required this.target,
    required this.practice,
  });
  final int count;
  final int target;
  final bool practice;

  @override
  Widget build(BuildContext context) => Dialog(
    alignment: Alignment.center,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          fit: StackFit.passthrough,
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 64,
                    color: AppColors.green,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Completed!',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$count / $target reps',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    practice ? 'Your practice session is saved.' : 'Your alarm session is saved. Time to start your day!',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Back to RiseRep'),
                  ),
                ],
              ),
            ),
            const Positioned.fill(child: CompletionConfetti()),
          ],
        ),
      ),
    ),
  );
}

class CompletionConfetti extends StatefulWidget {
  const CompletionConfetti({super.key});
  @override
  State<CompletionConfetti> createState() => _CompletionConfettiState();
}

class _CompletionConfettiState extends State<CompletionConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  late final List<_Particle> _particles;
  bool _started = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    final random = math.Random(21);
    const colors = [
      AppColors.green,
      Color(0xFFFFC857),
      Color(0xFF76B7FF),
      Color(0xFFFF8B9A),
      Color(0xFFAA8EE8),
    ];
    _particles = List.generate(
      48,
      (i) => _Particle(
        right: i.isOdd,
        speedX: 45 + random.nextDouble() * 110,
        speedY: 160 + random.nextDouble() * 160,
        rotation: random.nextDouble() * math.pi,
        spin: random.nextDouble() * 8 - 4,
        color: colors[i % colors.length],
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) {
      _animation.stop();
    } else if (!_started) {
      _started = true;
      _animation.forward();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: _reduceMotion
        ? const SizedBox.expand()
        : CustomPaint(painter: _ConfettiPainter(_animation, _particles)),
  );
}

class _Particle {
  const _Particle({
    required this.right,
    required this.speedX,
    required this.speedY,
    required this.rotation,
    required this.spin,
    required this.color,
  });
  final bool right;
  final double speedX, speedY, rotation, spin;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.animation, this.particles) : super(repaint: animation);
  final Animation<double> animation;
  final List<_Particle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = animation.value;
    if (progress <= 0 || progress >= 1) return;
    final seconds = progress * 1.8;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final particle in particles) {
      final x =
          size.width * (particle.right ? .95 : .05) +
          (particle.right ? -1 : 1) * particle.speedX * seconds;
      final y =
          size.height * .6 -
          particle.speedY * seconds +
          220 * seconds * seconds;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(particle.rotation + particle.spin * seconds);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3, -5, 6, 10),
          const Radius.circular(1),
        ),
        Paint()..color = particle.color.withValues(alpha: 1 - progress),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.particles != particles;
}
