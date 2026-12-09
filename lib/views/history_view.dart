import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/session_record.dart';

class HistoryView extends StatelessWidget {
  const HistoryView({super.key, required this.controller});

  final AlarmController controller;

  @override
  Widget build(BuildContext context) {
    final records = controller.snapshot.history;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Your morning log.',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 12),
        const Text(
          'A record of completed alarms, practice sessions and emergency dismissals.',
        ),
        const SizedBox(height: 28),
        if (records.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(Icons.wb_sunny_outlined, size: 56, color: AppColors.green),
                SizedBox(height: 16),
                Text('Your first movement starts the story.'),
                SizedBox(height: 8),
                Text('Try a practice session in the Move tab.'),
              ],
            ),
          )
        else
          ...records.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                color: Colors.white,
                child: ListTile(
                  leading: Icon(
                    r.outcome == SessionOutcome.emergency
                        ? Icons.health_and_safety_outlined
                        : r.outcome == SessionOutcome.practice
                        ? Icons.fitness_center_rounded
                        : Icons.check_circle_outline,
                    color: AppColors.green,
                  ),
                  title: Text(r.exercise.label),
                  subtitle: Text(
                    '${shortDate(r.at)} at ${alarmTime(context, r.at.hour, r.at.minute)} · ${r.outcome.name}',
                  ),
                  trailing: Text(
                    '${r.count}/${r.target}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
