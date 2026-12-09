import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/alarm.dart';
import '../models/exercise.dart';
import '../widgets/exercise_art.dart';
import '../widgets/section_heading.dart';

class AlarmEditorView extends StatefulWidget {
  const AlarmEditorView({super.key, required this.controller, this.alarm});

  final AlarmController controller;
  final Alarm? alarm;

  @override
  State<AlarmEditorView> createState() => _AlarmEditorViewState();
}

class _AlarmEditorViewState extends State<AlarmEditorView> {
  late final TextEditingController _label;
  late TimeOfDay _time;
  late Exercise _exercise;
  late int _target;
  late Set<int> _days;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final a = widget.alarm;
    _label = TextEditingController(text: a?.label ?? 'A fresh start');
    _time = TimeOfDay(hour: a?.hour ?? 7, minute: a?.minute ?? 0);
    _exercise = a?.exercise ?? Exercise.armRaises;
    _target = a?.target ?? 5;
    _days = {...?a?.days};
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final days = _days.toList()..sort();
      await widget.controller.save(
        Alarm(
          id: widget.alarm?.id ?? DateTime.now().millisecondsSinceEpoch,
          hour: _time.hour,
          minute: _time.minute,
          label: _label.text.trim().isEmpty
              ? 'A fresh start'
              : _label.text.trim(),
          exercise: _exercise,
          target: _target,
          days: days,
          enabled: widget.alarm?.enabled ?? true,
          nextAt: Alarm.nextOccurrence(
            _time.hour,
            _time.minute,
            days,
            DateTime.now(),
          ),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this alarm?'),
        content: const Text('This removes its schedule from your device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) {
      try {
        await widget.controller.delete(widget.alarm!.id);
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.alarm == null ? 'New alarm' : 'Edit alarm'),
      actions: [
        if (widget.alarm != null)
          IconButton(
            tooltip: 'Delete alarm',
            onPressed: _saving ? null : _delete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            Text(
              'YOUR MORNING STARTS AT',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (t != null) setState(() => _time = t);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      alarmTime(context, _time.hour, _time.minute),
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(width: 16),
                    const Icon(Icons.edit_outlined),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _label,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Alarm name'),
            ),
            const SectionHeading('Repeat'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                7,
                (i) => FilterChip(
                  label: Text(
                    ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i],
                  ),
                  selected: _days.contains(i + 1),
                  onSelected: (yes) => setState(
                    () => yes ? _days.add(i + 1) : _days.remove(i + 1),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('No days selected means a one-time alarm.'),
            const SectionHeading('Choose your movement'),
            ...Exercise.values.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: _exercise == e ? AppColors.mint : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _exercise = e),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          ExerciseArt(exercise: e, size: 66),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.label,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                Text(e.subtitle),
                              ],
                            ),
                          ),
                          Icon(
                            _exercise == e
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: AppColors.green,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SectionHeading('Repetition target'),
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: _target > 1
                      ? () => setState(() => _target--)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: Text(
                    '$_target reps',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: _target < 30
                      ? () => setState(() => _target++)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Choose a comfortable target. Emergency dismissal is always available.',
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Saving…' : 'Save alarm'),
            ),
          ],
        ),
      ),
    ),
  );
}
