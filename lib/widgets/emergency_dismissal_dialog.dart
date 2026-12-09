import 'dart:async';

import 'package:flutter/material.dart';

/// An intentional fallback, never a shortcut to a successful exercise result.
class EmergencyDismissalDialog extends StatefulWidget {
  const EmergencyDismissalDialog({super.key});

  @override
  State<EmergencyDismissalDialog> createState() =>
      _EmergencyDismissalDialogState();
}

class _EmergencyDismissalDialogState extends State<EmergencyDismissalDialog>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _hold;
  bool _acknowledged = false;
  bool _completed = false;
  int? _pointer;
  Timer? _confirmation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hold = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  void _cancelHold() {
    _confirmation?.cancel();
    _confirmation = null;
    _pointer = null;
    if (!_completed) _hold.reset();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _cancelHold();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _confirmation?.cancel();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Emergency stop'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Use this if you feel pain, cannot safely exercise, or camera tracking prevents completion. Your alarm keeps ringing until the stop is confirmed.',
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _acknowledged,
            onChanged: (value) {
              _cancelHold();
              setState(() => _acknowledged = value ?? false);
            },
            title: const Text(
              'I understand this records an emergency stop, not a completed exercise.',
            ),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (buttonContext) => Semantics(
              button: true,
              enabled: _acknowledged,
              label: 'Hold continuously for five seconds to stop the alarm',
              child: Listener(
                onPointerDown: (event) {
                  if (!_acknowledged || _pointer != null || _completed) return;
                  _pointer = event.pointer;
                  _hold.forward(from: 0);
                  _confirmation = Timer(const Duration(seconds: 5), () {
                    if (!mounted || _completed || _pointer == null) return;
                    _completed = true;
                    Navigator.pop(context, true);
                  });
                },
                onPointerMove: (event) {
                  if (_pointer != event.pointer) return;
                  final box = buttonContext.findRenderObject() as RenderBox?;
                  if (box != null &&
                      !(Offset.zero & box.size).contains(
                        box.globalToLocal(event.position),
                      )) {
                    _cancelHold();
                  }
                },
                onPointerUp: (event) {
                  if (_pointer == event.pointer) _cancelHold();
                },
                onPointerCancel: (event) {
                  if (_pointer == event.pointer) _cancelHold();
                },
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) => Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _acknowledged
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Hold 5 seconds to stop',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _acknowledged
                                ? Theme.of(context).colorScheme.onPrimary
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: _hold.value,
                          color: Theme.of(context).colorScheme.onPrimary,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Releasing early resets the hold.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Continue exercise'),
      ),
    ],
  );
}
