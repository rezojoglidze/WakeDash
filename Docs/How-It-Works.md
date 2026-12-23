# How it works

## An alarm you can't snooze

1. A user's alarm is an AlarmKit alarm, so iOS rings it through Silent mode and Focus, even if WakeDash isn't running.
2. **Stop** and **Solve to wake up** run App Intents (`StopGuardIntent`, `OpenChallengeIntent`). Both call
   `WakeEngine.handleDismissal`, which opens an episode (`WakeSession`) and schedules a *re-ring*: 2 minutes later,
   or 1 minute with Tough love.
3. Each correct answer pushes the re-ring back. Solving everything ends the episode and cancels it.
4. If the alarm has a stay-awake check, one more question rings 7 minutes later.
5. After 10 unanswered re-rings (20 with Tough love) it gives up, but the challenge still shows the next time the
   app opens, for up to 12 hours.

`WakeStateMachine` holds these rules as pure functions.

## Rules the engine keeps

- **One operation at a time.** Intents, the challenge and the list change the same alarms. `WakeEngine.serialized`
  queues everything that awaits the system. Code inside a serialized block must not call another serialized method:
  it would wait for itself.
- **Never lose the safety net.** A re-ring's ID is saved before it is scheduled, the new one is scheduled before the
  old one is cancelled, and a failure is retried once.
- **Unsolved demands add up.** A second alarm merges into the unsolved challenge; it never makes it easier.
- **Unknown isn't empty.** If the system can't list its alarms, nothing is switched off.
- **Say when it won't ring.** Alarms the system refused are in `unscheduled`, are marked "Won't ring", and don't count
  as the next alarm.

## Reconciliation

`WakeEngine.refresh()` runs on launch, on becoming active, and when AlarmKit reports a change. It reschedules alarms the
system lost, switches off one-time alarms that have rung (their due date is stored for this), expires old episodes, and
starts the challenge if an alarm is ringing but no button was tapped. That last case doesn't silence the system alert:
the alarm volume may be up while the media volume is at zero.

## The challenge window

`ChallengeWindow` shows the challenge in its own `UIWindow`. A `fullScreenCover` can't be presented while a sheet or
dialog is open, and an alarm must not depend on that.

## Storage

| What | Where |
|---|---|
| Alarms, wake-up history | SwiftData (`SwiftDataStore`), saved explicitly after each change |
| Unsolved episode, stay-awake checks, one-time due dates | `UserDefaults` (`UserDefaultsWakeStateStore`) |
| Preferences | `UserDefaults` (`Preferences`) |
