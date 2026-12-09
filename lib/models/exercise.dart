enum Exercise {
  pushUps(
    'push_ups',
    'Push-ups',
    'Strength, one rep at a time',
    'Place your phone low, slightly to your side. Keep one shoulder, elbow, wrist and hip visible; your legs can stay outside the frame. Keep your torso roughly horizontal as you lower and push back up.',
    [
      'Begin in the upper push-up position, on your toes or knees.',
      'Bend your elbow as you lower, then straighten it to push back up.',
      'Keep your camera-side arm and hip visible throughout the movement.',
    ],
  ),
  armRaises(
    'arm_raises',
    'Standing arm raises',
    'A standing start to your morning',
    'Stand facing the camera. Keep your shoulders, elbows and hips visible. Your hands may leave the frame overhead if both elbows stay clearly visible above your shoulders.',
    [
      'Stand upright with both arms by your sides.',
      'Raise both arms out to the sides and overhead.',
      'Lower both arms to your sides to complete one rep.',
    ],
  );

  const Exercise(
    this.id,
    this.label,
    this.subtitle,
    this.placement,
    this.steps,
  );
  final String id;
  final String label;
  final String subtitle;
  final String placement;
  final List<String> steps;
  static Exercise fromId(String? id) => Exercise.values.firstWhere(
    (e) => e.id == id,
    orElse: () => Exercise.armRaises,
  );
}
