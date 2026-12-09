import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../core/app_theme.dart';
import '../models/exercise.dart';
import '../widgets/exercise_art.dart';
import 'verification_view.dart';

class ExercisesView extends StatelessWidget {
  const ExercisesView({super.key, required this.controller});

  final AlarmController controller;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
    children: [
      Text(
        'Find your movement.',
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      const SizedBox(height: 12),
      const Text(
        'Two ways to get moving. Try a practice session before setting your alarm.',
      ),
      const SizedBox(height: 24),
      ...Exercise.values.map(
        (e) => Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.label,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(e.subtitle),
                      ],
                    ),
                  ),
                  ExerciseArt(exercise: e, size: 92),
                ],
              ),
              const SizedBox(height: 18),
              ...e.steps.asMap().entries.map(
                (s) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('${s.key + 1}. ${s.value}'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                e.placement,
                style: const TextStyle(color: AppColors.green),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => VerificationView(app: controller, exercise: e),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Practice 5 reps'),
              ),
            ],
          ),
        ),
      ),
      const Text(
        'Choose a movement you can perform comfortably. Counting is a prototype estimate, not a professional form assessment.',
      ),
    ],
  );
}
