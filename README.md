# RiseRep

RiseRep is an Android alarm app that helps you start the day with movement.
Create a one-time or repeating alarm, choose standing arm raises or push-ups,
and set a repetition target. The alarm opens a camera-based verification
session, with emergency dismissal available at any time.

## Features implemented

- Create, edit, enable, disable, and delete alarms.
- Schedule one-time alarms or choose days of the week for repeating alarms.
- Choose an exercise and set a target from 1 to 30 repetitions.
- Ring with the device's alarm sound and show an alarm notification.
- Open movement verification from the alarm screen or notification.
- Detect movements on-device with the camera and Google ML Kit pose detection.
  Camera frames are not recorded or uploaded.
- Save completed, practice, and emergency-dismissal sessions to on-device
  history.
- Keep the display awake and temporarily use maximum screen brightness during
  active camera verification, restoring the previous brightness when it ends
  or pauses.
- Restore alarm schedules after reboot and recalculate local schedules after
  the device time or time zone changes.

## First launch and permissions

On first launch, RiseRep shows a short setup screen. **Continue setup** opens
Android's system prompts for camera and notification access. Android handles
exact-alarm permission through a separate system settings screen. All of these
permissions can be granted later from **Alarm readiness** in the app.

Camera permission is used for movement verification. Notifications are used to
show a ringing alarm and its shortcut. Exact-alarm access allows alarms to ring
at the chosen time. Full-screen alarm access is optional: allow it if you want
the alarm screen to open over the lock screen; otherwise, open the alarm
notification.

## Set and use an alarm

1. Install and open RiseRep on an Android device.
2. Grant camera, notification, and exact-alarm access during setup, or later
   from **Alarm readiness**.
3. Tap **New alarm**, choose its time, repeat days, exercise, and repetition
   target, then save.
4. At alarm time, complete the selected movement or use **Emergency
   dismissal** if needed.

The alarm uses the device's alarm volume and continues until dismissed or
completed. Device shutdown, force-stopping the app, Do Not Disturb, and
manufacturer battery restrictions can affect alarm delivery.

## Movement verification and camera setup

The app analyzes a stream of camera frames with Google's on-device ML Kit pose
detector. Place the phone so the landmarks needed for your chosen exercise are
visible; avoid cropping or obscuring the relevant arm.

### Standing arm raises

- Face the camera and frame your body from the hips through the head.
- Keep both shoulders, hips, and elbows clearly visible, and show your hands
  when your arms are down.
- Begin with both arms down, raise both arms overhead,
  then lower them to your sides.
- Both elbows must remain clearly visible. If a hand leaves the frame overhead,
  its elbow must be substantially above the shoulder with the upper arm pointing
  upward. Visible wrists must still confirm the raised position. Hands need to
  be visible at the starting and finishing position by your sides.
  Shoulder-height movements do not complete an overhead repetition.

### Push-ups

- Position the phone low at your side so one full side of your body is visible.
- The counter follows the elbow angle and checks the shoulder, hip, and a visible ankle
  or knee for a roughly horizontal, aligned body. If clothing hides the ankle,
  the knee can take its place. The shoulder, elbow, wrist, and hip must stay
  visible. Knee push-ups are also supported.
- Start with the elbow straight, bend it as you lower, then straighten it to
  push back up.
- Both exercises require two consecutive observations at each
  endpoint and a full cycle of at least 300 ms, without holding either position. Arm raises tolerate up to 500 ms of tracking loss during a rep; longer
  loss or invalid body alignment resets the unfinished movement. Push-ups
  reset on lost tracking. Completed repetitions remain counted.

Pose detection relies on visual landmark estimates and movement-angle
thresholds. Lighting, camera position, occlusion, and device performance may
affect recognition. Test camera framing and alarm delivery on the device.

## Platform support

Alarm scheduling and camera verification are implemented for Android. Other
platforms can preview and save alarm settings but do not schedule ringing
alarms or provide camera verification.

## Development and validation

Run the Flutter checks with:

```text
flutter analyze
flutter test
```

Build an Android debug APK with:

```text
flutter build apk --debug
```

## Reliability checks

Overlapping alarms wait in firing order. Dismissing the current alarm promotes
the next queued alarm and keeps the sound playing. Each session keeps the
exercise and target captured when it fired. Active and queued alarms cannot be
deleted until dismissed. Completion and emergency history are saved together
with the queue transition. The completion screen appears after saving without
waiting for camera cleanup. Cleanup and saving have bounded waits; a failed save
can be retried using the same practice session ID to avoid duplicate history.

Run the native storage regressions with:

```text
node tools/check-native.mjs
```

This requires Node.js, a JDK, Android SDK Sources, and Kotlin. Set
JAVA_HOME, ANDROID_SDK_ROOT, and KOTLIN_HOME if they are installed outside the
Windows defaults used by the script. The checks use Android's JSON implementation
and in-memory preferences; they do not simulate OS alarm delivery.

Before a classroom demonstration, test on the intended Android phone:

1. Set two alarms a minute apart. Leave the first ringing until the second fires.
   Complete the first: the second must still ring with its own exercise target.
2. Complete one session and emergency-dismiss another. Check the outcome, count,
   and target in History, then reopen the app and confirm they remain saved.
3. Try standing elbow bends, shoulder-height raises, and a cropped camera frame:
   none should count. Check that full push-ups and overhead raises do count.
4. Background and resume verification, and briefly leave the frame. The camera
   must recover without adding a partial rep or leaving brightness elevated.
5. Test delivery with the screen locked, after reboot, and after changing an alarm.
   Check notification, exact-alarm, full-screen, and camera permission denial.

Recognition thresholds remain prototype heuristics and need trials with real
users, lighting, and phone placements. Automated checks do not establish
production alarm reliability or certify exercise form.
