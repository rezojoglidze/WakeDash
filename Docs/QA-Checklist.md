# Manual checks

Unit tests cover the logic, and `WakeDashUITests` the first launch and one real alarm on a simulator. These need an iPhone.

## Ringing
- [ ] Rings with the phone locked, in Silent mode, and with a Focus on.
- [ ] Rings after WakeDash is swiped away in the app switcher, and after restarting the iPhone, before and after unlocking.
- [ ] **How often does the custom sound play?** Leave an alarm alone for three minutes. If it plays only once, the backups
      have to follow every 2 minutes.
- [ ] Ignoring an alarm completely: how iOS shows a backup that comes due while the first alert is still up.
- [ ] **Stop** on the lock screen: rings again after 2 minutes (1 in a strong current).
- [ ] Silencing by swiping, with the side button, the volume buttons and on a paired Apple Watch: it rings again.
- [ ] Opening the app from the Home Screen while it rings shows the mission, and finishing it silences the alarm.
- [ ] Two alarms at the same minute lead to one mission, and finishing it silences both.
- [ ] Each of the nine sounds is the one that rings, and sounds good on the iPhone's speaker.

## Skipping
- [ ] Skip once, then don't open WakeDash: that morning stays silent and the next one rings.
- [ ] Skip a longer stretch over a weekend; the first morning back rings. Undo brings everything back.
- [ ] Two weeks after a pause, without opening WakeDash in between, the alarm still rings.

## Widgets and Live Activity
- [ ] Small and medium widget, the three on the Lock Screen, and StandBy at night (red) show the next alarm.
- [ ] They move on after a ring, after a change in the app, and after **Skip once** in the widget.
- [ ] Tapping **Stop** on a locked iPhone starts the Live Activity with the right time. It ends with the mission.
- [ ] Dynamic Island: compact, expanded, and together with another activity.

## Wake-up check
- [ ] The notification arrives on time; "I'm awake" works from the lock screen, also after WakeDash was swiped away.
- [ ] Without an answer the alarm rings 2 minutes later. With notifications off, it rings at the time of the check.
- [ ] Holding Pebble's paw in the app answers it; a short tap doesn't.
- [ ] Deleting the alarm in between cancels it.

## Missions
- [ ] **Dive:** scanning works in a dark room with the light, on curved packaging, and for QR codes.
- [ ] Dive with **Any code**: a random QR code and a product barcode each stop the alarm, without registering one.
- [ ] Dive with the camera denied, and while another app uses it (FaceTime): the mask fogs up and sums are offered.
- [ ] Leaving in the middle and coming back continues where it was; so does closing WakeDash in the app switcher.
- [ ] The tone resumes after a phone call and after returning from the Home Screen.
- [ ] Works with headphones, a Bluetooth speaker and CarPlay connected.
- [ ] The emergency stop ends the alarm, and a repeating alarm still rings the next day.
- [ ] Haptics feel right: stones by weight, shells, a pull, an alarm that sinks, the roll. They don't interrupt the tone.
- [ ] The sea runs smoothly (Instruments, 120 Hz iPhone) and the iPhone stays cool during a long mission.
- [ ] Low Power Mode stops the waves.
- [ ] The wheels of the editor: every row can be felt, a flick stops close by, and a swipe on the settings never turns them.

## Permissions
- [ ] Fresh install, first alarm set to **Once**, "Allow": the sea with the alarm appears at once. Repeat a few times.
- [ ] Deny alarms, then allow them in Settings: the sea thaws and the alarm rings.
- [ ] Deny notifications: Settings explains why reminders don't arrive.
- [ ] A bedtime reminder arrives at the right time.

## Changes over time
- [ ] Change the time zone, and set the clock across a daylight saving change: the shown time stays the same.
- [ ] Update over the previous version: alarms, history and preferences survive.

## Languages
- [ ] Switch to ქართული: the next alert, its buttons, the notifications, widgets and Live Activity are in Georgian.
- [ ] Switch back with alarms scheduled: they ring at the same time, in English.
- [ ] Change the language of WakeDash in the Settings app: the app follows.
- [ ] A Georgian speaker reads through every screen.
- [ ] VoiceOver with a Georgian voice, if one is installed: labels and sums are understandable.

## Accessibility
- [ ] VoiceOver through the first launch and a full challenge.
- [ ] Largest text size, Reduce Motion, Increase Contrast.
- [ ] Setting a time with VoiceOver: swipe up and down on Hour and Minutes, or type it.
