import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';

class FirstRunSetupDialog extends StatefulWidget {
  const FirstRunSetupDialog({super.key, required this.controller});

  final AlarmController controller;

  @override
  State<FirstRunSetupDialog> createState() => _FirstRunSetupDialogState();
}

class _FirstRunSetupDialogState extends State<FirstRunSetupDialog> {
  bool _working = false;

  AlarmController get controller => widget.controller;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
    titlePadding: EdgeInsets.zero,
    title: Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Icon(
            Icons.wb_twilight_rounded,
            color: AppColors.green,
            size: 36,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'A better morning starts here',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5),
        ),
      ],
    ),
    content: SizedBox(
      width: 420,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'A couple of quick permissions let RiseRep ring on time and count your movement. Your camera stays on this device.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            _status(
              context,
              Icons.notifications_active_outlined,
              'On-time alarms',
              'Notifications and exact scheduling',
              controller.permissions.notifications &&
                  controller.permissions.exact,
            ),
            const SizedBox(height: 10),
            _status(
              context,
              Icons.camera_alt_outlined,
              'Movement verification',
              'Camera access to count your reps',
              controller.permissions.camera,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _working ? null : () => _continueSetup(context),
              icon: _working
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.arrow_forward_rounded),
              label: Text(
                controller.permissions.camera &&
                        controller.permissions.notifications &&
                        controller.permissions.exact
                    ? 'You’re all set'
                    : controller.permissions.camera &&
                          controller.permissions.notifications
                    ? 'Enable exact alarms'
                    : 'Continue setup',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Maybe later'),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _continueSetup(BuildContext context) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      if (controller.permissions.camera &&
          controller.permissions.notifications &&
          controller.permissions.exact) {
        if (context.mounted) Navigator.pop(context);
        return;
      } else if (!controller.permissions.camera ||
          !controller.permissions.notifications) {
        await controller.platform.request('runtime');
      } else if (!controller.permissions.exact) {
        await controller.platform.request('exact');
      } else {
        Navigator.pop(context);
      }
      await controller.refresh();
      if (context.mounted &&
          controller.permissions.camera &&
          controller.permissions.notifications &&
          controller.permissions.exact) {
        Navigator.pop(context);
      }
    } catch (error) {
      if (context.mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Widget _status(
    BuildContext context,
    IconData icon,
    String title,
    String detail,
    bool ready,
  ) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.mint.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.green),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(detail, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        Icon(
          ready ? Icons.check_circle_rounded : Icons.circle_outlined,
          color: ready ? AppColors.green : AppColors.muted,
          size: 20,
        ),
      ],
    ),
  );
}
