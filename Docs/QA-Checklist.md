# Manual checks

Unit tests cover the logic, and `WakeDashUITests` the first launch and one real alarm on a simulator. These need an iPhone.

## Ringing
- [ ] Rings with the phone locked, in Silent mode, and with a Focus on.
- [ ] Rings after WakeDash is swiped away in the app switcher, and after restarting the iPhone.
- [ ] **Stop** on the lock screen: rings again after 2 minutes (1 with Tough love).
- [ ] Silencing with the side or volume buttons: note whether iOS runs the Stop intent. If not, the challenge must still
      show when the app is opened.
- [ ] Opening the app from the Home Screen while it rings shows the challenge, and solving silences the alarm.
- [ ] Stay-awake check rings 7 minutes after solving; not if the alarm was deleted meanwhile.
- [ ] Each of the three sounds is the one that rings.

## Challenge
- [ ] The tone resumes after a phone call and after returning from the Home Screen.
- [ ] Works with headphones, a Bluetooth speaker and CarPlay connected.
- [ ] A repeating alarm still rings the next day.
- [ ] Haptics feel right on keys, wrong answers and success.

## Permissions
- [ ] Deny alarms, then allow them in Settings: "Won't ring" disappears and the alarm rings.
- [ ] Deny notifications: Settings explains why reminders don't arrive.
- [ ] A bedtime reminder arrives at the right time.

## Changes over time
- [ ] Change the time zone, and set the clock across a daylight saving change: the shown time stays the same.
- [ ] Update over the previous version: alarms, history and preferences survive.

## Accessibility
- [ ] VoiceOver through the first launch and a full challenge.
- [ ] Largest text size, Reduce Motion, Increase Contrast.
