import 'package:flutter/foundation.dart';

import '../models/onboarding_step.dart';

class OnboardingController extends ChangeNotifier {
  int _index = 0;
  int get index => _index;
  int get length => OnboardingStep.steps.length;
  bool get isLast => index == length - 1;

  void select(int index) {
    if (index < 0 || index >= length || index == _index) return;
    _index = index;
    notifyListeners();
  }
}
