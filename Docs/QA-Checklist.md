# Manual checks

Unit tests cover the logic, and `WakeDashUITests` the first launch and one real alarm on a simulator. These need an iPhone.

## Ringing
- [ ] Rings with the phone locked, in Silent mode, and with a Focus on.
- [ ] Rings after WakeDash is swiped away in the app switcher, and after restarting the iPhone, before and after unlocking.
- [ ] **How often does the custom sound play?** Leave an alarm alone for three minutes. If it plays only once, the backups
      have to follow every 2 minutes.
- [ ] Ignoring an alarm completely: how iOS shows a backup that comes due while the first alert is still up.
- [ ] **Stop** on the lock screen: rings again after 2 minutes (1 with Tough love).
- [ ] Silencing by swiping, with the side button, the volume buttons and on a paired Apple Watch: it rings again.
- [ ] Opening the app from the Home Screen while it rings shows the mission, and finishing it silences the alarm.
- [ ] Two alarms at the same minute lead to one mission, and finishing it silences both.
- [ ] Each of the nine sounds is the one that rings, and sounds good on the iPhone's speaker.

## Wake-up check
- [ ] The notification arrives on time; "I'm awake" works from the lock screen, also after WakeDash was swiped away.
- [ ] Without an answer the alarm rings 2 minutes later. With notifications off, it rings at the time of the check.
- [ ] Deleting the alarm in between cancels it.

## Missions
- [ ] **Barcode:** scanning works in a dark room with the light, on curved packaging, and for QR codes.
- [ ] Barcode with **Any code**: a random QR code and a product barcode each stop the alarm, without registering one.
- [ ] Barcode with the camera denied, and while another app uses it (FaceTime): math is offered.
- [ ] Leaving in the middle and coming back continues where it was; so does closing WakeDash in the app switcher.
- [ ] The tone resumes after a phone call and after returning from the Home Screen.
- [ ] Works with headphones, a Bluetooth speaker and CarPlay connected.
- [ ] The emergency stop ends the alarm, and a repeating alarm still rings the next day.
- [ ] Haptics feel right on keys, tiles, mistakes and success.

## Permissions
- [ ] Fresh install, first alarm set to **Once**, "Allow": the alarm list appears at once. Repeat a few times.
- [ ] Deny alarms, then allow them in Settings: "Won't ring" disappears and the alarm rings.
- [ ] Deny notifications: Settings explains why reminders don't arrive.
- [ ] A bedtime reminder arrives at the right time.

## Changes over time
- [ ] Change the time zone, and set the clock across a daylight saving change: the shown time stays the same.
- [ ] Update over the previous version: alarms, history and preferences survive.

## Accessibility
- [ ] VoiceOver through the first launch and a full challenge.
- [ ] Largest text size, Reduce Motion, Increase Contrast.
