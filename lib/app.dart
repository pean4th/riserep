import 'package:flutter/material.dart';

import 'controllers/alarm_controller.dart';
import 'core/app_theme.dart';
import 'repositories/alarm_repository.dart';
import 'services/alarm_platform.dart';
import 'views/home_view.dart';

class RiseRepApp extends StatefulWidget {
  const RiseRepApp({super.key});
  @override
  State<RiseRepApp> createState() => _RiseRepAppState();
}

class _RiseRepAppState extends State<RiseRepApp> {
  late final AlarmController controller;
  @override
  void initState() {
    super.initState();
    final platform = AlarmPlatform();
    controller = AlarmController(AlarmRepository(platform), platform);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RiseRep',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: HomeView(controller: controller),
  );
}
