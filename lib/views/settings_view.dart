import 'package:flutter/material.dart';

import '../controllers/alarm_controller.dart';
import '../core/formatters.dart';
import '../widgets/section_heading.dart';
import 'onboarding_view.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key, required this.controller});
  final AlarmController controller;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alarm readiness')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('Give your next morning a reliable start.'),
          if (!controller.platform.supported)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Open RiseRep on Android to enable scheduled alarms and camera verification.',
              ),
            ),
          const SectionHeading('Device access'),
          _permission(
            context,
            'Exact alarms',
            'Allow RiseRep to schedule an alarm at your chosen time.',
            controller.permissions.exact,
            'exact',
          ),
          _permission(
            context,
            'Camera',
            'Allow camera access to track movement during alarm verification.',
            controller.permissions.camera,
            'camera',
          ),
          _permission(
            context,
            'Notifications',
            'Show the ringing alarm and its verification shortcut.',
            controller.permissions.notifications,
            'notifications',
          ),
          _permission(
            context,
            'Full-screen alarms',
            'Allow the alarm screen to appear over the lock screen. Otherwise, open the notification.',
            controller.permissions.fullScreen,
            'fullScreen',
          ),
          const SectionHeading('Before your first alarm'),
          const Text(
            'Check your Android alarm volume and test an alarm a few minutes ahead. Device shutdown, force-stop, Do Not Disturb and manufacturer battery settings can affect delivery.',
          ),
          const SectionHeading('Your privacy'),
          const Text(
            'Pose detection runs on your device. RiseRep does not record or upload camera footage. Alarm settings and the latest 200 session records stay on this device.',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('Getting started'),
            subtitle: const Text(
              'Review exercises, camera placement and alarm pinning.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => const OnboardingView(canClose: true),
              ),
            ),
          ),
          const SectionHeading('About RiseRep'),
          const Text(
            'Version 0.1.0 · Student prototype. Push-ups and standing arm raises. Emergency dismissal is always available.',
          ),
        ],
      ),
    ),
  );
  Widget _permission(
    BuildContext context,
    String title,
    String detail,
    bool granted,
    String key,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
    title: Text(title),
    subtitle: Text(detail),
    trailing: granted
        ? const Icon(Icons.check_circle_outline)
        : TextButton(
            onPressed: !controller.platform.supported
                ? null
                : () async {
                    try {
                      await controller.platform.request(key);
                      await controller.refresh();
                    } catch (e) {
                      if (context.mounted) showError(context, e);
                    }
                  },
            child: const Text('Allow'),
          ),
  );
}
