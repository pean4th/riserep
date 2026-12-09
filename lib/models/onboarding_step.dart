enum OnboardingArt { welcome, exercises, camera, focus }

class OnboardingStep {
  const OnboardingStep(this.title, this.description, this.art);
  final String title;
  final String description;
  final OnboardingArt art;

  static const steps = [
    OnboardingStep(
      'Wake up. Move. Rise.',
      'Choose a wake-up time and a small exercise goal. When your alarm rings, complete your reps to start your morning.',
      OnboardingArt.welcome,
    ),
    OnboardingStep(
      'A movement that fits you',
      'Choose push-ups or standing arm raises, then set your repetition target. Try Practice first to find a comfortable movement and camera position.',
      OnboardingArt.exercises,
    ),
    OnboardingStep(
      'Small room? Make it work.',
      'For push-ups, show one shoulder, elbow, wrist and hip; your legs can stay outside the frame. For arm raises, show both shoulders, elbows and hips, plus your hands when lowered. Camera frames stay on your device.',
      OnboardingArt.camera,
    ),
    OnboardingStep(
      'Stay with your morning',
      'Real alarms request Android screen pinning. Accept its prompt to stay in RiseRep while you exercise. Completion releases the pin. Android’s unpin gesture remains available. If you feel pain or tracking fails, Emergency help offers a five-second hold to stop.',
      OnboardingArt.focus,
    ),
  ];
}
