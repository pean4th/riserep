import 'package:flutter/material.dart';

import '../models/exercise.dart';
import '../core/app_theme.dart';

class ExerciseArt extends StatelessWidget {
  const ExerciseArt({super.key, required this.exercise, this.size = 110});
  final Exercise exercise;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: exercise.label,
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ExercisePainter(exercise)),
    ),
  );
}

class _ExercisePainter extends CustomPainter {
  _ExercisePainter(this.exercise);
  final Exercise exercise;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120, size.height / 120);
    final p = Paint()
      ..color = AppColors.green
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(
      const Offset(60, 60),
      55,
      Paint()..color = AppColors.mint,
    );
    void line(double x, double y, double a, double b) =>
        canvas.drawLine(Offset(x, y), Offset(a, b), p);
    if (exercise == Exercise.armRaises) {
      canvas.drawCircle(const Offset(60, 28), 7, p);
      line(60, 40, 60, 74);
      line(60, 44, 39, 28);
      line(39, 28, 31, 13);
      line(60, 44, 81, 28);
      line(81, 28, 89, 13);
      line(60, 74, 45, 103);
      line(60, 74, 75, 103);
    } else {
      canvas.drawCircle(const Offset(28, 45), 7, p);
      line(37, 52, 72, 64);
      line(72, 64, 99, 87);
      line(40, 54, 36, 76);
      line(36, 76, 45, 91);
      line(99, 87, 105, 91);
      p
        ..strokeWidth = 2
        ..color = AppColors.green.withValues(alpha: .3);
      line(17, 96, 108, 96);
    }
  }

  @override
  bool shouldRepaint(_ExercisePainter old) => old.exercise != exercise;
}
